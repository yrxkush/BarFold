import Foundation
import CoreFoundation

final class SavedFile: UndoStore {
    private let folder: URL
    init(in folder: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/BarFold", isDirectory: true)) {
        self.folder = folder
    }
    private var url: URL { folder.appendingPathComponent("original-v1.json") }
    func load() throws -> SavedState? {
        do {
            let data = try Data(contentsOf: url)
            let state = try JSONDecoder().decode(SavedState.self, from: data)
            guard state.version == 1 else { throw Problem("Unsupported backup version.") }
            return state
        } catch let e as CocoaError where e.code == .fileReadNoSuchFile { return nil }
        catch { throw Problem("Could not read the saved original. BarFold left it in place.") }
    }
    func save(_ original: SavedState) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                               attributes: [.posixPermissions: 0o700])
        let payload = try JSONEncoder().encode(original)
        try payload.write(to: url, options: .withoutOverwriting)
        guard try load() == original else { throw Problem("Could not verify the undo file.") }
    }
    func clear() throws { try FileManager.default.removeItem(at: url) }
}

final class MacSettings: SettingsIO {
    static func isExpectedFolder(_ url: URL) -> Bool {
        url.standardizedFileURL.resolvingSymlinksInPath().path == Item.folder.standardizedFileURL.resolvingSymlinksInPath().path
    }
    private let cc = Item.domain.path as CFString
    private let agent = Item.id as CFString
    private let who = kCFPreferencesCurrentUser
    private let any = kCFPreferencesAnyHost
    private let current = kCFPreferencesCurrentHost
    private let failure = Problem("Control Center preferences are unavailable. Select its Preferences folder and allow app data access if prompted.")

    init(selected: URL) throws {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        guard os.majorVersion == 27, os.minorVersion == 3 else {
            throw Problem("This version only writes settings on macOS 27.3.x.")
        }
        guard Self.isExpectedFolder(selected) else { throw Problem("Select the Control Center Preferences folder shown in the picker.") }
        try checkAccess()
    }

    private func checkAccess() throws {
        let url = Item.plist
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true,
              FileManager.default.isReadableFile(atPath: url.path) else { throw failure }
    }

    private func sync(_ domain: CFString, _ host: CFString) throws {
        guard CFPreferencesSynchronize(domain, who, host) else { throw failure }
    }

    func getList() throws -> Data? {
        try checkAccess()
        try sync(cc, any)
        guard let value = CFPreferencesCopyValue(Item.list as CFString, cc, who, any) else {
            // Never interpret a denied or empty domain as an empty layout.
            guard let keys = CFPreferencesCopyKeyList(cc, who, any) as? [String], !keys.isEmpty,
                  !keys.contains(Item.list) else { throw failure }
            return nil
        }
        guard let bytes = value as? Data else { throw Problem("Unsupported Control Center data. No layout was replaced.") }
        return bytes
    }
    func setList(_ data: Data?, ifCurrent old: Data?) throws {
        guard try getList() == old else { throw Problem("Another menu bar change was in progress. Please retry.") }
        CFPreferencesSetValue(Item.list as CFString, data as CFData?, cc, who, any)
        try sync(cc, any)
    }
    private func host(_ scope: Scope) -> CFString { scope == .account ? any : current }
    func readFlag(_ scope: Scope) throws -> Flag {
        try sync(agent, host(scope))
        return try Flag(CFPreferencesCopyValue(Item.visible as CFString, agent, who, host(scope)))
    }
    func writeFlag(_ scope: Scope, _ flag: Flag) throws {
        let value = flag.object.map { NSNumber(value: $0) }
        CFPreferencesSetValue(Item.visible as CFString, value, agent, who, host(scope))
        try sync(agent, host(scope))
    }
}
