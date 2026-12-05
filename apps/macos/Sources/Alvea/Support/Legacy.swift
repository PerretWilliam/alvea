import Foundation

/// Renames: Kanba → Ruche → Alvéa. The old names' data folder and settings move over once, at the first launch of Alvéa.
enum Legacy {
    /// `ALVEA_<name>`, else the old `RUCHE_<name>`. ponytail: the RUCHE_ fallback is for one version (1.1.x); delete it afterwards.
    static func env(_ name: String) -> String? {
        let e = ProcessInfo.processInfo.environment
        return e["ALVEA_" + name] ?? e["RUCHE_" + name]
    }

    static let oldFolders = ["Ruche", "Kanban"]
    static let oldDomains = ["fr.williamperret.ruche", "fr.williamperret.kanban"]

    static func migrate(support: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0],
                        defaults: UserDefaults = .standard, domains: [String] = oldDomains) {
        let fm = FileManager.default
        let new = support.appendingPathComponent("Alvea")
        if !fm.fileExists(atPath: new.path), let old = oldFolders.map({ support.appendingPathComponent($0) }).first(where: { fm.fileExists(atPath: $0.path) }) {
            try? fm.moveItem(at: old, to: new)
        }
        // Every setting (data folder, selected board, setupDone…), newest domain first; a value already set wins.
        for domain in domains {
            for (k, v) in defaults.persistentDomain(forName: domain) ?? [:] where defaults.object(forKey: k) == nil { defaults.set(v, forKey: k) }
        }
        // A remembered folder that was the old default now lives at the new one.
        if let f = defaults.string(forKey: "dataFolder"), oldFolders.contains(where: { support.appendingPathComponent($0).path == f }) { defaults.set(new.path, forKey: "dataFolder") }
    }
}
