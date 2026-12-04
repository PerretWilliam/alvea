import SwiftUI

enum ColumnColor: String, Codable, CaseIterable, Identifiable {
    case gray, blue, green, orange, purple, pink, teal, red
    var id: Self { self }
    var color: Color {
        switch self {
        case .gray: .gray; case .blue: .blue; case .green: .green; case .orange: .orange
        case .purple: .purple; case .pink: .pink; case .teal: .teal; case .red: .red
        }
    }
    var label: String {
        ["gray": "Gris", "blue": "Bleu", "green": "Vert", "orange": "Orange",
         "purple": "Violet", "pink": "Rose", "teal": "Turquoise", "red": "Rouge"][rawValue]!
    }
}

struct Column: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name: String
    var color: ColumnColor
}

/// One tab: its own columns and cards. A card's `status` is the id of its column.
/// By convention the last column is the "done" one (dimmed cards, emptied by the trash button).
struct Board: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var columns = Board.defaultColumns
    var cards: [Card] = []
    var closed: Bool?   // hidden from the tabs (still listed in the Projets menu); nil = open
    var parent: UUID?   // set = a phase (sub-board) of that board; its own columns and cards
    var repo: String?   // GitHub "owner/name" of a top-level board (its phases share it); nil = none

    /// The last column means "done" (a board with a single column has none).
    func isDone(_ column: String) -> Bool { columns.count > 1 && columns.last?.id == column }

    // Fixed ids so cards saved before columns became dynamic ("todo"/"doing"/"done") still match.
    static let defaultColumns = [Column(id: "todo", name: "À faire", color: .gray),
                                 Column(id: "doing", name: "En cours", color: .blue),
                                 Column(id: "done", name: "Terminé", color: .green)]
}

enum Priority: Int, Codable, CaseIterable, Identifiable {
    case low, medium, high
    var id: Int { rawValue }
    var label: String { ["Basse", "Moyenne", "Haute"][rawValue] }
    var color: Color { [Color.green, .orange, .red][rawValue] }
}

struct Card: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var notes = ""
    var priority = Priority.medium
    var due: Date?
    var status = ""
    var tags: [String] = []
    var agents: [Agent] = []
}

// Tolerant decoding so cards saved before a field existed still load.
extension Card {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        priority = try c.decodeIfPresent(Priority.self, forKey: .priority) ?? .medium
        due = try c.decodeIfPresent(Date.self, forKey: .due)
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? ""
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        agents = try c.decodeIfPresent([Agent].self, forKey: .agents) ?? []
    }
}

/// GitHub repo of a board: "owner/name", read from what people paste (URL, ssh remote, slug).
enum GitHub {
    /// "owner/name" from `owner/name`, `https://github.com/owner/name(.git)(/…)` or `git@github.com:owner/name.git`; nil if not one.
    static func slug(_ s: String) -> String? {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        for p in ["https://", "http://", "git@", "ssh://git@", "www."] where t.hasPrefix(p) { t.removeFirst(p.count) }
        for p in ["github.com/", "github.com:"] where t.hasPrefix(p) { t.removeFirst(p.count) }
        let parts = t.split(separator: "/").prefix(2).map(String.init)
        guard parts.count == 2 else { return nil }
        let name = parts[1].hasSuffix(".git") ? String(parts[1].dropLast(4)) : parts[1]
        let ok = { (x: String) in !x.isEmpty && x.allSatisfy { $0.isLetter || $0.isNumber || "-_.".contains($0) } }
        return ok(parts[0]) && ok(name) ? "\(parts[0])/\(name)" : nil
    }

    /// The repo's own logo among its file paths: an `icon` before a `logo`, the biggest size number, then the shortest path.
    static func logoPath(_ paths: [String]) -> String? {
        let skip = ["node_modules", "test", "fixture", "email", "maskable", "mono", "dark"]
        func rank(_ p: String) -> (Int, Int, Int)? {
            let name = (p as NSString).lastPathComponent.lowercased(), ext = (name as NSString).pathExtension
            guard ["png", "svg", "jpg"].contains(ext), !skip.contains(where: p.lowercased().contains) else { return nil }
            let kind = name.contains("icon") ? 0 : name.contains("logo") ? 1 : nil
            let size = Int(name.split { !$0.isNumber }.last ?? "") ?? 0
            return kind.map { ($0, -size, p.count) }
        }
        return paths.compactMap { p in rank(p).map { (p, $0) } }.min { $0.1 < $1.1 }?.0
    }

    static func url(_ repo: String) -> URL { URL(string: "https://github.com/\(repo)")! }

    /// `#123` becomes a Markdown link to that issue or PR (GitHub redirects /issues/N to a PR).
    private static let issueRef = try! NSRegularExpression(pattern: #"(?<![\w\[/&#])#(\d+)\b"#)
    // ponytail: also inside inline `code`; skip code spans if that ever bothers.
    static func linkIssues(_ s: String, repo: String) -> String {
        issueRef.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s),
                                          withTemplate: "[#$1](https://github.com/\(NSRegularExpression.escapedTemplate(for: repo))/issues/$1)")
    }
}
