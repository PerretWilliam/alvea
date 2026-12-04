import Foundation

/// Kanba → Ruche (December 2026): the old name's data folder and settings move over once, at the first launch of Ruche.
enum Legacy {
    static func migrate() {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let old = support.appendingPathComponent("Kanban"), new = support.appendingPathComponent("Ruche")
        if !fm.fileExists(atPath: new.path), fm.fileExists(atPath: old.path) { try? fm.moveItem(at: old, to: new) }
        guard let o = UserDefaults(suiteName: "fr.williamperret.kanban") else { return }
        for k in ["dataFolder", "selectedBoard"] where UserDefaults.standard.object(forKey: k) == nil {
            if let v = o.object(forKey: k) { UserDefaults.standard.set(v, forKey: k) }
        }
    }
}
