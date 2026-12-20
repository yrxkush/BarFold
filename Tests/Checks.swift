import Foundation

func verify(_ message: String, _ test: @autoclosure () throws -> Bool) throws {
    guard try test() else { throw Problem("FAILED — " + message) }
    print("PASS   " + message)
}
func rejects(_ task: () throws -> Void) -> Bool {
    do { try task(); return false } catch { return true }
}
func encode(_ a: [Any]) throws -> Data {
    try PropertyListSerialization.data(fromPropertyList: a, format: .binary, options: 0)
}
func decode(_ data: Data?) throws -> NSArray {
    guard let data, let array = try PropertyListSerialization.propertyList(from: data, format: nil) as? NSArray
        else { throw Problem("Missing list.") }
    return array
}
final class Fake: SettingsIO {
    var bytes: Data?
    var flags: [Scope: Flag] = [:]
    var writes = 0
    var block = false
    var onChange: (() throws -> Void)?
    func getList() throws -> Data? { bytes }
    func setList(_ data: Data?, ifCurrent old: Data?) throws {
        try onChange?()
        guard old == bytes, !block else { throw Problem("Uncommitted change") }
        writes += 1
        bytes = data
    }
    func readFlag(_ scope: Scope) throws -> Flag { flags[scope] ?? .absent }
    func writeFlag(_ scope: Scope, _ flag: Flag) throws { writes += 1; flags[scope] = flag }
}
@main struct Checks {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let history = SavedFile(in: root)
        defer { try? FileManager.default.removeItem(at: root) }
        let key = ["bundle": ["_0": Item.id]]
        let other = ["bundle": ["_0": "test.elsewhere"]]
        let extra: [String: Any] = ["isAllowed": true, "private": ["values": [42, 11]], "location": other]
        let original: [Any] = [other, extra, key, ["isAllowed": true, "order": 7]]
        let system = Fake()
        let tool = Visibility(io: system, undo: history)
        system.bytes = try encode(original)
        system.flags[.machine] = .on
        let start = try tool.inspect()
        try tool.hide()
        try verify("Both visibility flags and only the target record changed",
            try decode(system.bytes).isEqual(to: [other, extra, key, ["isAllowed": false, "order": 7]]) &&
            system.flags[.machine] == .off && system.flags[.account] == .off)
        let count = system.writes
        try tool.hide()
        try verify("No changes when already hidden", system.writes == count)
        try tool.hide(refresh: true)
        try verify("Refresh does not replace original", try history.load() == start && system.writes == count+2)
        system.bytes = try encode([other, ["isAllowed": false], key, ["isAllowed": false, "order": 9]])
        try Visibility(io: system, undo: SavedFile(in: root)).restore()
        try verify("Restore keeps newer changes and survives relaunch",
            try decode(system.bytes).isEqual(to: [other, ["isAllowed": false], key, ["isAllowed": true, "order": 9]]) &&
            system.flags[.machine] == .on && system.flags[.account] == .absent && history.load() == nil)
        for fixture in [nil, try encode([]), try encode([other, extra]), try encode([key, ["order": 2]]), try encode([key, ["isAllowed": false]])] as [Data?] {
            system.bytes = fixture
            try tool.hide()
            try tool.restore()
            let ok = fixture == nil ? system.bytes == nil : try decode(fixture).isEqual(decode(system.bytes))
            guard ok else { throw Problem("Round trip failed.") }
        }
        try verify("Missing, empty and pre-existing states round-trip", try history.load() == nil)
        let initialCount = system.writes
        for bad in [Data([0, 1, 2]), try encode([key]), try encode([key, "wrong"]), try encode([key, extra, key, extra]),
                    try encode([key, ["isAllowed": 1]]), try encode([["bundle": ["newField": Item.id]], extra])] {
            system.bytes = bad
            guard rejects({ try tool.hide() }) else { throw Problem("Accepted bad menu record.") }
        }
        try verify("Corrupt, duplicate and unknown records fail before writing", system.writes == initialCount)
        system.bytes = try encode(original)
        system.block = true
        try verify("Denied write rolls back flags and clears undo", rejects { try tool.hide() } && (try tool.inspect()) == start && history.load() == nil)
        system.block = false
        system.onChange = { [weak system] in
            system?.bytes = try encode([other, ["order": 123], key, extra])
            system?.onChange = nil
        }
        try verify("Concurrent layout edit is retained", rejects { try tool.hide() } &&
                   (try decode(system.bytes)).isEqual(to: [other, ["order": 123], key, extra]))
        try tool.hide()
        system.block = true
        try verify("Failed restore keeps backup for retry", rejects { try tool.restore() } && (try history.load()) != nil)
        system.block = false
        try tool.restore()
        try verify("Can retry restore", try history.load() == nil)
        try verify("Unrelated folder is refused", !MacSettings.isExpectedFolder(root))
        try preferenceCheck(in: root.appendingPathComponent("prefs"), list: encode(original))
        print("All tests passed. No live settings used.")
    }
}
