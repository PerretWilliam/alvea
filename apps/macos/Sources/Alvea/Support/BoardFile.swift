import Foundation

/// Portable JSON format for one board: `{"format":"kanban","version":1,"name":…,"columns":[…],"cards":[…]}`.
struct BoardFile: Codable {
    var format = "kanban"
    var version = 1
    var name: String
    var columns: [Column]
    var cards: [Card]
    var phases: [BoardFile]?   // a whole tab: the phases after the main board
}

enum BoardIO {
    static var encoder: JSONEncoder {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]; return e
    }

    enum Format: String, CaseIterable {
        case json, csv, markdown, pdf
        var ext: String { self == .markdown ? "md" : rawValue }
        var label: String { ["JSON", "CSV", "Markdown", "Rapport PDF"][Self.allCases.firstIndex(of: self)!] }
    }

    static func day(_ d: Date?) -> String { d.map { $0.formatted(.iso8601.year().month().day()) } ?? "" }

    /// One row per card (a tab with phases gets a leading Phase column); UTF-8 with BOM so Excel reads accents correctly.
    static func csv(_ tab: [Board]) -> String {
        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        let multi = tab.count > 1
        var rows = [(multi ? "Phase," : "") + "Colonne,Titre,Notes,Priorité,Échéance,Tags,Agents"]
        for b in tab {
            let name = Dictionary(uniqueKeysWithValues: b.columns.map { ($0.id, $0.name) })
            for col in b.columns { for c in b.cards where c.status == col.id {
                rows.append(((multi ? [b.name] : []) + [name[c.status] ?? "", c.title, c.notes, c.priority.label, day(c.due), c.tags.joined(separator: ", "), c.agents.map(\.summary).joined(separator: "; ")]).map(q).joined(separator: ","))
            } }
        }
        return "\u{FEFF}" + rows.joined(separator: "\r\n") + "\r\n"
    }

    /// `# Tab`, its columns as `##`; each phase as `## Phase` with its columns as `###`.
    static func markdown(_ tab: [Board]) -> String {
        func body(_ b: Board, _ h: String) -> String {
            var out = ""
            for col in b.columns {
                out += "\n\(h) \(col.name)\n\n"
                for c in b.cards where c.status == col.id {
                    let meta: [String?] = ["Priorité : \(c.priority.label)", c.due.map { "échéance \(day($0))" }, c.tags.isEmpty ? nil : c.tags.map { "#\($0)" }.joined(separator: " "), c.agents.isEmpty ? nil : "agents : " + c.agents.map(\.summary).joined(separator: ", ")]
                    out += "- [\(col.id == b.columns.last?.id ? "x" : " ")] **\(c.title)** — \(meta.compactMap { $0 }.joined(separator: " · "))\n"
                    for l in c.notes.split(separator: "\n", omittingEmptySubsequences: true) { out += "  \(l)\n" }
                }
            }
            return out
        }
        return "# \(tab[0].name)\n" + body(tab[0], "##") + tab.dropFirst().map { "\n## \($0.name)\n" + body($0, "###") }.joined()
    }

    /// File contents for a board, or for a tab (its main board first, then its phases), in the given format.
    static func data(_ b: Board, as format: Format) throws -> Data { try data([b], as: format) }
    static func data(_ tab: [Board], as format: Format) throws -> Data {
        switch format {
        case .json:
            var f = BoardFile(name: tab[0].name, columns: tab[0].columns, cards: tab[0].cards)
            if tab.count > 1 { f.phases = tab.dropFirst().map { BoardFile(name: $0.name, columns: $0.columns, cards: $0.cards) } }
            return try encoder.encode(f)
        case .csv: return Data(csv(tab).utf8)
        case .markdown: return Data(markdown(tab).utf8)
        case .pdf: return BoardPDF.data(tab)
        }
    }

    /// The tab in a JSON share file: the main board first (fresh ids; orphan cards go to the first column), then its
    /// phases; nil if it is not one.
    static func decode(_ data: Data) -> [Board]? {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        guard let f = try? d.decode(BoardFile.self, from: data), f.format == "kanban", !f.columns.isEmpty else { return nil }
        func make(_ f: BoardFile) -> Board? {
            guard !f.columns.isEmpty else { return nil }
            var cards = f.cards
            let ids = Set(f.columns.map(\.id))
            for i in cards.indices where !ids.contains(cards[i].status) { cards[i].status = f.columns[0].id }
            return Board(name: f.name, columns: f.columns, cards: cards)
        }
        let root = make(f)!
        return [root] + (f.phases ?? []).compactMap(make).map { var p = $0; p.parent = root.id; return p }
    }
}
