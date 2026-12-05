import Testing
import Foundation
@testable import Alvea

@Suite(.serialized) struct LegacyTests {
    private func sandbox() -> (support: URL, defaults: UserDefaults, domain: String) {
        let support = FileManager.default.temporaryDirectory.appendingPathComponent("alvea-legacy-" + UUID().uuidString)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        return (support, UserDefaults(suiteName: "test." + UUID().uuidString)!, "test.old." + UUID().uuidString)
    }

    @Test func movesRucheFolderAndSettings() throws {
        let (support, defaults, domain) = sandbox()
        let ruche = support.appendingPathComponent("Ruche")
        try FileManager.default.createDirectory(at: ruche, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: ruche.appendingPathComponent("boards.json"))
        UserDefaults.standard.setPersistentDomain(["dataFolder": "/custom/dir", "setupDone": true, "selectedBoard": "B"], forName: domain)
        defer { UserDefaults.standard.removePersistentDomain(forName: domain) }
        defaults.set("kept", forKey: "selectedBoard")   // an existing value is never overwritten

        Legacy.migrate(support: support, defaults: defaults, domains: [domain])
        #expect(FileManager.default.fileExists(atPath: support.appendingPathComponent("Alvea/boards.json").path))
        #expect(!FileManager.default.fileExists(atPath: ruche.path))
        #expect(defaults.string(forKey: "dataFolder") == "/custom/dir" && defaults.bool(forKey: "setupDone") && defaults.string(forKey: "selectedBoard") == "kept")
    }

    @Test func movesKanbanFolderAndKeepsExistingAlvea() throws {
        let (support, defaults, _) = sandbox()
        try FileManager.default.createDirectory(at: support.appendingPathComponent("Kanban"), withIntermediateDirectories: true)
        Legacy.migrate(support: support, defaults: defaults, domains: [])
        #expect(FileManager.default.fileExists(atPath: support.appendingPathComponent("Alvea").path))

        try FileManager.default.createDirectory(at: support.appendingPathComponent("Ruche"), withIntermediateDirectories: true)
        Legacy.migrate(support: support, defaults: defaults, domains: [])   // Alvea exists: Ruche stays where it is
        #expect(FileManager.default.fileExists(atPath: support.appendingPathComponent("Ruche").path))
    }

    @Test func rewritesADataFolderThatWasTheOldDefault() {
        let (support, defaults, _) = sandbox()
        defaults.set(support.appendingPathComponent("Ruche").path, forKey: "dataFolder")
        Legacy.migrate(support: support, defaults: defaults, domains: [])
        #expect(defaults.string(forKey: "dataFolder") == support.appendingPathComponent("Alvea").path)
    }

    @Test func envFallsBackToRuche() {
        defer { unsetenv("ALVEA_LEGACYTEST"); unsetenv("RUCHE_LEGACYTEST") }
        #expect(Legacy.env("LEGACYTEST") == nil)
        setenv("RUCHE_LEGACYTEST", "old", 1)
        #expect(Legacy.env("LEGACYTEST") == "old")
        setenv("ALVEA_LEGACYTEST", "new", 1)
        #expect(Legacy.env("LEGACYTEST") == "new")
    }
}
