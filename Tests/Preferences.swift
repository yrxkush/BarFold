import Foundation
import CoreFoundation

// Test the same macOS preference API on a disposable, absolute-path domain.
// The production preference adapter is never initialized here.
final class TemporaryPreferences: SettingsIO {
    private let path: CFString
    private let user = kCFPreferencesCurrentUser
    private let host = kCFPreferencesAnyHost
    init(_ root: URL) {
        path = root.appendingPathComponent("fixture").path as CFString
    }
    func sync() throws {
        if !CFPreferencesSynchronize(path, user, host) { throw Problem("Test domain sync failed") }
    }
    func getList() throws -> Data? {
        try sync()
        return CFPreferencesCopyValue(Item.list as CFString, path, user, host) as? Data
    }
    func setList(_ data: Data?, ifCurrent old: Data?) throws {
        guard try getList() == old else { throw Problem("Concurrent edit in fixture") }
        CFPreferencesSetValue(Item.list as CFString, data as CFData?, path, user, host)
        try sync()
    }
    private func key(_ scope: Scope) -> CFString {
        ((scope == .account ? "a." : "b.") + Item.visible) as CFString
    }
    func readFlag(_ scope: Scope) throws -> Flag {
        try sync()
        return try Flag(CFPreferencesCopyValue(key(scope), path, user, host))
    }
    func writeFlag(_ scope: Scope, _ flag: Flag) throws {
        CFPreferencesSetValue(key(scope), flag.object.map { NSNumber(value: $0) }, path, user, host)
        try sync()
    }
}

func preferenceCheck(in root: URL, list: Data) throws {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let storage = TemporaryPreferences(root)
    try storage.setList(list, ifCurrent: nil)
    try storage.writeFlag(.machine, .on)
    let history = SavedFile(in: root)
    let tool = Visibility(io: storage, undo: history)
    let baseline = try tool.inspect()
    try tool.hide()
    try verify("Temporary CFPreferences domain persists the hide request", try tool.inspect().item == .hidden)
    try tool.restore()
    try verify("Temporary CFPreferences domain round-trips", try tool.inspect() == baseline &&
        decode(storage.getList()).isEqual(decode(list)))
}
