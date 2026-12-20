import Foundation
import CoreFoundation

// The only menu item this program can select. No input for other identifiers.
enum Item {
    static let id = "com.apple.accessibility.AXVisualSupportAgent"
    static let visible = "NSStatusItem VisibleCC Item-0"
    static let list = "trackedApplications"
    static let control = "group.com.apple.controlcenter"
    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.com.apple.controlcenter/Library/Preferences", isDirectory: true)
    static let domain = folder.appendingPathComponent(control)
    static let plist = domain.appendingPathExtension("plist")
}

struct Problem: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

enum Flag: String, Codable {
    case absent, on, off
    init(_ object: Any?) throws {
        if let object {
            guard let n = object as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else {
                throw Problem("macOS uses an unfamiliar visibility setting. No new changes were requested.")
            }
            self = n.boolValue ? .on : .off
        } else { self = .absent }
    }
    var object: Bool? { self == .absent ? nil : self == .on }
}

struct Record: Equatable, Codable {
    var exists: Bool
    var allowed: Flag
    static let missing = Record(exists: false, allowed: .absent)
    static let hidden = Record(exists: true, allowed: .off)
    static let shown = Record(exists: true, allowed: .on)
}

struct SavedState: Codable, Equatable {
    let version: Int
    let machine: Flag
    let account: Flag
    let item: Record
    let listExisted: Bool
}

// Control Center encodes a dictionary as alternating property-list keys and values.
// Work on one flag in the latest copy and retain unknown keys and positions.
struct MenuList {
    private var pairs: [Any]
    private var found: Int?
    private(set) var record: Record = .missing
    private static let identity = ["bundle": ["_0": Item.id]]
    private static let malformed = Problem("This menu bar list has an unfamiliar format. BarFold stopped to protect your layout.")

    init(_ data: Data?) throws {
        guard let data else { pairs = []; return }
        guard !data.isEmpty, data.count < 16 * 1024 * 1024,
              let list = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [Any],
              list.count % 2 == 0 else { throw Self.malformed }
        pairs = list
        for k in stride(from: 0, to: pairs.count, by: 2) {
            guard let key = list[k] as? [String: Any], !key.isEmpty,
                  let value = list[k+1] as? [String: Any] else { throw Self.malformed }
            guard let bundle = key["bundle"] else { continue }
            guard let fields = bundle as? [String: Any], let identifier = fields["_0"] as? String
                else { throw Self.malformed }
            if identifier != Item.id { continue }
            guard found == nil, key.count == 1, fields.count == 1 else { throw Self.malformed }
            found = k
            record = Record(exists: true, allowed: try Flag(value["isAllowed"]))
        }
    }

    func replacing(with next: Record, keepEmpty: Bool) throws -> Data? {
        var copy = pairs
        if let k = found {
            guard var details = copy[k+1] as? [String: Any] else { throw Self.malformed }
            if next.exists {
                details["isAllowed"] = next.allowed.object
                copy[k+1] = details
            } else {
                // Only remove an entry we created. If macOS added metadata,
                // preserve it and release just our visibility override.
                details.removeValue(forKey: "isAllowed")
                let expected: NSDictionary = ["location": Self.identity, "menuItemLocations": [Self.identity]]
                if expected.isEqual(details) || details.isEmpty {
                    copy.removeSubrange(k...k+1)
                } else {
                    copy[k+1] = details
                }
            }
        } else if next.exists {
            var value: [String: Any] = ["location": Self.identity, "menuItemLocations": [Self.identity]]
            value["isAllowed"] = next.allowed.object
            copy.append(Self.identity)
            copy.append(value)
        }
        if copy.isEmpty && !keepEmpty { return nil }
        return try PropertyListSerialization.data(fromPropertyList: copy, format: .binary, options: 0)
    }
}

enum Scope: CaseIterable { case machine, account }

protocol SettingsIO: AnyObject {
    func getList() throws -> Data?
    func setList(_ data: Data?, ifCurrent old: Data?) throws
    func readFlag(_ scope: Scope) throws -> Flag
    func writeFlag(_ scope: Scope, _ flag: Flag) throws
}
protocol UndoStore: AnyObject {
    func load() throws -> SavedState?
    func save(_ original: SavedState) throws
    func clear() throws
}

final class Visibility {
    private let io: SettingsIO
    private let undo: UndoStore
    init(io: SettingsIO, undo: UndoStore) { self.io = io; self.undo = undo }

    func inspect() throws -> SavedState {
        let data = try io.getList()
        let list = try MenuList(data)
        return try SavedState(version: 1, machine: io.readFlag(.machine), account: io.readFlag(.account),
                              item: list.record, listExisted: data != nil)
    }

    private func setMenu(_ desired: Record, keepEmpty: Bool = true) throws {
        let raw = try io.getList()
        let list = try MenuList(raw)
        if list.record == desired { return }
        let changed = try list.replacing(with: desired, keepEmpty: keepEmpty)
        try io.setList(changed, ifCurrent: raw)
        let verified = try MenuList(io.getList()).record
        guard verified == desired || (!desired.exists && verified.allowed == .absent) else {
            throw Problem("Control Center did not keep the change.")
        }
    }

    private func setFlag(_ scope: Scope, _ value: Flag) throws {
        if try io.readFlag(scope) == value { return }
        try io.writeFlag(scope, value)
        guard try io.readFlag(scope) == value else { throw Problem("The visibility change did not persist.") }
    }

    func hide(refresh: Bool = false) throws {
        let before = try inspect()
        let saved = try undo.load()
        if saved == nil { try undo.save(before) }
        do {
            try setFlag(.machine, .off)
            try setFlag(.account, .off)
            // A fresh visibility transition can refresh a stale menu after wake.
            if before.item == .hidden && (refresh || saved == nil) { try setMenu(.shown) }
            try setMenu(.hidden)
            let current = try inspect()
            guard current.item == .hidden, current.machine == .off, current.account == .off
                else { throw Problem("macOS reset the visibility setting.") }
        } catch {
            let detail = error.localizedDescription
            do {
                try apply(before)
                if saved == nil { try undo.clear() }
            } catch {
                throw Problem("\(detail) The original settings are saved. Use Restore to finish undoing the change.")
            }
            throw Problem("\(detail) Prior settings restored.")
        }
    }

    private func apply(_ state: SavedState) throws {
        guard state.version == 1 else { throw Problem("This backup needs a different version of BarFold.") }
        _ = try inspect()
        try setFlag(.machine, state.machine)
        try setFlag(.account, state.account)
        if state.item.allowed == .absent, try MenuList(io.getList()).record.allowed == .off {
            try setMenu(.shown)
        }
        try setMenu(state.item, keepEmpty: state.listExisted)
        let check = try inspect()
        guard check.account == state.account, check.machine == state.machine,
              check.item == state.item || (!state.item.exists && check.item.allowed == .absent)
        else { throw Problem("The original settings are still saved. Try Restore again.") }
    }

    func restore() throws {
        guard let original = try undo.load() else { throw Problem("No saved change to restore.") }
        try apply(original)
        try undo.clear()
    }
}
