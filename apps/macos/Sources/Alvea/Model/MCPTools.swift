import Foundation

struct MCPError: Error { let message: String; init(_ m: String) { message = m } }

/// What the MCP tools work on: a copy of the boards (the pending proposal if there is one, else the real ones).
/// Tools never touch the app directly; `Store.propose` turns the difference into a diff the user approves.
struct Workspace {
    var boards: [Board]
    var selected: UUID
    var filter: ViewFilter?     // set_filter: shown at once, not part of the data
    var select: UUID?           // select_board: switches the tab at once

    // MARK: lookups (a reference is a name or an id, case-insensitive)

    private func same(_ ref: String, _ vals: String...) -> Bool { vals.contains { ref.caseInsensitiveCompare($0) == .orderedSame } }

    /// The board named by `ref`, or the tab on screen (the first board if the selection is stale).
    func boardIndex(_ ref: String?) throws -> Int {
        if let ref {
            guard let i = boards.firstIndex(where: { same(ref, $0.id.uuidString, $0.name) }) else {
                throw MCPError("board not found: \(ref) (have: \(boards.map(\.name)))")
            }
            return i
        }
        guard !boards.isEmpty else { throw MCPError("there are no boards: create one with add_board") }
        return boards.firstIndex { $0.id == selected } ?? 0
    }
    func colIndex(_ b: Board, _ ref: String) throws -> Int {
        guard let i = b.columns.firstIndex(where: { same(ref, $0.id, $0.name) }) else { throw MCPError("column not found: \(ref) (have: \(b.columns.map(\.name)))") }
        return i
    }
    func findCard(_ ref: String) throws -> (board: Int, card: Int) {
        for (bi, b) in boards.enumerated() { if let ci = b.cards.firstIndex(where: { same(ref, $0.id.uuidString) }) { return (bi, ci) } }
        throw MCPError("card not found: \(ref)")
    }

    // MARK: parsing arguments

    static func date(_ s: String) throws -> Date? {
        if s.isEmpty { return nil }
        let f = ISO8601DateFormatter()
        for o: ISO8601DateFormatter.Options in [.withInternetDateTime, [.withInternetDateTime, .withFractionalSeconds], .withFullDate, [.withFullDate, .withTime, .withColonSeparatorInTime]] {
            f.formatOptions = o
            if let d = f.date(from: s) { return d }
        }
        throw MCPError("invalid date: \(s) (use ISO 8601, e.g. 2026-12-31)")
    }
    static func iso(_ d: Date) -> String { ISO8601DateFormatter().string(from: d) }

    static func agent(_ x: Any) throws -> Agent {
        if let s = x as? String { return Agent(name: s) }
        guard let d = x as? [String: Any], let n = d["name"] as? String, !n.isEmpty else { throw MCPError("an agent needs a name (e.g. claude, codex, gemini, me)") }
        return Agent(name: n, model: d["model"] as? String ?? "", effort: d["effort"] as? String ?? "")
    }
    static func color(_ s: String) throws -> ColumnColor {
        guard let c = ColumnColor(rawValue: s) else { throw MCPError("color must be one of \(ColumnColor.allCases.map(\.rawValue))") }
        return c
    }
    static func orNull(_ s: String?) -> Any { s ?? NSNull() }
    static func repo(_ s: String) throws -> String {
        guard let r = GitHub.slug(s) else { throw MCPError("repo must be owner/name or a GitHub URL") }
        return r
    }
    static func priority(_ s: String) throws -> Priority {
        guard let p = ["low": Priority.low, "medium": .medium, "high": .high][s] else { throw MCPError("priority must be low, medium or high") }
        return p
    }

    /// Sets the fields present in `a` (absent = unchanged); `column` is looked up in `b`.
    func apply(_ c: inout Card, _ a: [String: Any], _ b: Board) throws {
        if let l = a["agents"] as? [Any] { c.agents = try l.map(Self.agent) }
        if let v = a["title"] as? String { c.title = v }
        if let v = a["notes"] as? String { c.notes = v }
        if let v = a["priority"] as? String { c.priority = try Self.priority(v) }
        if let v = a["tags"] as? [String] { c.tags = v }
        if let v = a["due"] as? String { c.due = try Self.date(v) }
        if let v = a["column"] as? String { c.status = b.columns[try colIndex(b, v)].id }
    }

    func makeCard(_ a: [String: Any], _ b: Board) throws -> Card {
        var c = Card(status: b.columns[0].id)
        try apply(&c, a, b)
        return c
    }

    /// Card order = array order: puts card `id` at 1-based position `pos` among the cards of its column.
    static func place(_ b: inout Board, _ id: UUID, _ pos: Int) {
        guard let from = b.cards.firstIndex(where: { $0.id == id }) else { return }
        let c = b.cards.remove(at: from)
        let col = b.cards.indices.filter { b.cards[$0].status == c.status }
        let at = col.isEmpty ? b.cards.count : pos <= col.count ? col[max(pos, 1) - 1] : col.last! + 1
        b.cards.insert(c, at: at)
    }

    // MARK: output

    static func json(_ o: Any) -> String {
        (try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys, .withoutEscapingSlashes])).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}

/// The MCP tools. `call` runs one on a workspace and returns the text sent back to the AI client.
extension Workspace {
    static let readOnly: Set = ["get_boards", "select_board", "set_filter", "export_board"]

    /// True when `new` differs from `old` only by progress on cards assigned to `actor` (an agent of the same kind,
    /// or the same name): a move to another column of the same board, checklist ticks. Such changes skip the review.
    static func progressOnly(_ old: [Board], _ new: [Board], actor: String) -> Bool {
        guard old.map(\.id) == new.map(\.id) else { return false }
        let kind = Agents.kind(actor)?.key
        func mine(_ c: Card) -> Bool { c.agents.contains { a in kind.map { Agents.kind(a.name)?.key == $0 } ?? (a.name.lowercased() == actor.lowercased()) } }
        var changed = false
        for (o, n) in zip(old, new) {
            var o2 = o, n2 = n; o2.cards = []; n2.cards = []
            guard o2 == n2, Set(o.cards.map(\.id)) == Set(n.cards.map(\.id)), o.cards.count == n.cards.count else { return false }
            for c in o.cards {
                let d = n.cards.first { $0.id == c.id }!
                if d == c { continue }
                var a = c, b = d
                a.status = ""; b.status = ""; a.notes = Checklist.unticked(a.notes); b.notes = Checklist.unticked(b.notes)
                guard a == b, mine(c) else { return false }
                changed = true
            }
        }
        return changed
    }

    mutating func call(_ name: String, _ args: [String: Any]) throws -> String {
        let a = args.filter { !($0.value is NSNull) }   // null = absent
        try Self.check(name, a)
        let board = a["board"] as? String
        switch name {
        case "get_boards": return try getBoards(a)
        case "add_cards", "update_cards":   // batch: each item takes the single tool's arguments (top-level ones like `board` are defaults); all or nothing
            let one = String(name.dropLast()), base = a.filter { $0.key != "cards" }
            guard let items = a["cards"] as? [[String: Any]], !items.isEmpty else { throw MCPError("\(name): `cards` must be a non-empty array of objects") }   // else "0 cards updated" looked like success
            let r = try items.map { try call(one, base.merging($0) { $1 }) }
            return one == "add_card" ? "[" + r.joined(separator: ",") + "]" : "\(r.count) cards updated"   // add: [{"id":…},…]
        case "add_card":
            let bi = try boardIndex(board), c = try makeCard(a, boards[bi])
            boards[bi].cards.append(c)
            if let p = a["position"] as? Int { Self.place(&boards[bi], c.id, p) }
            return Self.json(["id": c.id.uuidString])
        case "update_card":
            var (bi, ci) = try findCard(a["card_id"] as? String ?? "")
            var c = boards[bi].cards[ci]
            if let to = a["to_board"] as? String {   // another board: same-named column if any, else the first; `column` overrides
                let t = try boardIndex(to)
                if t != bi {
                    let old = boards[bi].columns.first { $0.id == c.status }?.name ?? ""
                    boards[bi].cards.remove(at: ci)
                    c.status = (boards[t].columns.first { $0.name.lowercased() == old.lowercased() } ?? boards[t].columns[0]).id
                    boards[t].cards.append(c); bi = t; ci = boards[t].cards.count - 1
                }
            }
            try apply(&c, a, boards[bi])
            boards[bi].cards[ci] = c
            if let p = a["position"] as? Int { Self.place(&boards[bi], c.id, p) }
            return "ok"
        case "reorder_cards":   // card_ids first, in that order, at the top of the column; the others keep their order after them
            let bi = try boardIndex(board), col = boards[bi].columns[try colIndex(boards[bi], a["column"] as? String ?? "")].id
            let ids = try (a["card_ids"] as? [String] ?? []).map { ref -> UUID in
                let (b, c) = try findCard(ref); return boards[b].cards[c].id
            }
            let listed = ids.compactMap { id in boards[bi].cards.first { $0.id == id } }
            guard listed.allSatisfy({ $0.status == col }), Set(ids).count == ids.count, listed.count == ids.count else { throw MCPError("card_ids must be distinct cards of that column") }
            let slots = boards[bi].cards.indices.filter { boards[bi].cards[$0].status == col }
            let seq = listed + slots.map { boards[bi].cards[$0] }.filter { c in !ids.contains(c.id) }
            for (s, c) in zip(slots, seq) { boards[bi].cards[s] = c }
            return "ok"
        case "delete_card":
            let (bi, ci) = try findCard(a["card_id"] as? String ?? "")
            boards[bi].cards.remove(at: ci); return "ok"
        case "clear_last_column":   // the app's trash button
            let bi = try boardIndex(board), last = boards[bi].columns.last!.id, n = boards[bi].cards.count
            boards[bi].cards.removeAll { $0.status == last }
            return "\(n - boards[bi].cards.count) cards deleted"
        case "add_column":
            let bi = try boardIndex(board)
            let color = try (a["color"] as? String).map(Self.color) ?? .gray
            let col = Column(name: a["name"] as? String ?? "", color: color)
            boards[bi].columns.append(col); return Self.json(["id": col.id])
        case "update_column":
            let bi = try boardIndex(board), ci = try colIndex(boards[bi], a["column"] as? String ?? "")
            if let n = a["name"] as? String { boards[bi].columns[ci].name = n }
            if let c = a["color"] as? String { boards[bi].columns[ci].color = try Self.color(c) }
            return "ok"
        case "delete_column":   // same rule as the app: its cards go to the left neighbour (or the new first column)
            let bi = try boardIndex(board), ci = try colIndex(boards[bi], a["column"] as? String ?? "")
            guard boards[bi].columns.count > 1 else { throw MCPError("cannot delete the last column") }
            let id = boards[bi].columns[ci].id, target = boards[bi].columns[ci == 0 ? 1 : ci - 1].id
            for k in boards[bi].cards.indices where boards[bi].cards[k].status == id { boards[bi].cards[k].status = target }
            boards[bi].columns.remove(at: ci); return "ok"
        case "add_board": return try addBoard(a)
        case "update_board":   // closed=true hides the tab (still listed in the Projets menu); false reopens it
            let bi = try boardIndex(a["board"] as? String ?? "")
            if let n = a["name"] as? String { boards[bi].name = n }
            if let c = a["closed"] as? Bool { boards[bi].closed = c ? true : nil }
            if let r = a["repo"] as? String {
                if boards[bi].parent != nil { throw MCPError("repo is set on the top-level board (its phases share it)") }
                boards[bi].repo = r.isEmpty ? nil : try Self.repo(r)
            }
            if let p = a["position"] as? Int {   // 1-based rank among the phases of its parent (their order in `boards`)
                guard let parent = boards[bi].parent else { throw MCPError("position only applies to phases (boards with a parent)") }
                let siblings = boards.indices.filter { boards[$0].parent == parent }
                let target = siblings[min(max(p, 1), siblings.count) - 1]
                boards.insert(boards.remove(at: bi), at: target)
            }
            return "ok"
        case "select_board":   // UI state, not data: applied at once
            select = boards[try boardIndex(a["board"] as? String ?? "")].id; return "ok"
        case "set_filter":     // screen state, not data; no argument clears it
            var f = ViewFilter()
            if let p = a["priority"] as? String { f.priority = try Self.priority(p) }
            if let t = a["tag"] as? String, !t.isEmpty { f.tag = t }
            if let g = a["agent"] as? String, !g.isEmpty { f.agent = g }
            f.query = a["query"] as? String ?? ""
            filter = f
            var out: [String: Any] = [:]
            if f.priority != nil { out["priority"] = a["priority"] }
            if let t = f.tag { out["tag"] = t }
            if let g = f.agent { out["agent"] = g }
            if !f.query.isEmpty { out["query"] = f.query }
            return Self.json(["filter": out])
        case "delete_board":
            let id = boards[try boardIndex(a["board"] as? String ?? "")].id
            boards.removeAll { $0.id == id || $0.parent == id }   // a board takes its phases with it
            return "ok"
        case "export_board": return try export(a)
        case "import_board": return try importBoard(a)
        default: throw MCPError("unknown tool: \(name)")
        }
    }

    /// Rejects what would otherwise be silently ignored (the AI then believes a filter or field was applied):
    /// unknown arguments, wrong types, values outside an enum, missing required ones. Unknown tools are left to `call`.
    static func check(_ name: String, _ a: [String: Any]) throws {
        guard let schema = MCPSchemas.byName[name]?["inputSchema"] as? [String: Any] else { return }
        let props = schema["properties"] as? [String: [String: Any]] ?? [:]
        for (k, v) in a {
            guard let p = props[k] else { throw MCPError("\(name): unknown argument `\(k)` (valid: \(props.keys.sorted().joined(separator: ", ")))") }
            let type = p["type"] as? String ?? ""
            let ok = switch type {
            case "string": v is String
            case "integer": v is Int
            case "boolean": v is Bool
            case "array": v is [Any]
            default: true
            }
            if !ok { throw MCPError("\(name): `\(k)` must be a \(type)") }
            if let e = p["enum"] as? [String], !e.contains(v as? String ?? "") { throw MCPError("\(name): `\(k)` must be one of \(e)") }
        }
        for r in schema["required"] as? [String] ?? [] where a[r] == nil { throw MCPError("\(name): missing `\(r)`") }
    }

    // MARK: bigger tools

    private func getBoards(_ a: [String: Any]) throws -> String {
        func arg(_ k: String) -> String? { (a[k] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        let f = ViewFilter(priority: try arg("priority").map(Self.priority), tag: arg("tag"), agent: arg("agent"), query: arg("query") ?? "")
        let one = arg("board"), column = arg("column"), repo = try arg("repo").map(Self.repo)
        var list = try one.map { [boards[try boardIndex($0)]] } ?? boards
        if let repo {   // a board linked to it, and its phases
            let ids = Set(boards.filter { $0.repo?.caseInsensitiveCompare(repo) == .orderedSame }.map(\.id))
            list = list.filter { ids.contains($0.id) || $0.parent.map(ids.contains) == true }
        }
        if let column, one != nil { _ = try colIndex(list[0], column) }   // a typo is an error, not an empty answer
        let summary = one == nil && f.isEmpty && column == nil   // every card of every board would be huge: counts only
        let out: [[String: Any]] = list.compactMap { b in
            func colName(_ id: String) -> String? { b.columns.first { $0.id == id }?.name }
            var o: [String: Any] = ["id": b.id.uuidString, "name": b.name]
            if let p = b.parent { o["parent"] = p.uuidString }
            if b.closed == true { o["closed"] = true }
            if let r = b.repo { o["repo"] = r }
            if summary {
                o["columns"] = b.columns.map { col in ["name": col.name, "cards": b.cards.filter { $0.status == col.id }.count] as [String: Any] }
                return o
            }
            let cards = b.cards.enumerated().filter { _, c in
                f.matches(c) && (column == nil || [c.status, colName(c.status) ?? ""].contains { $0.caseInsensitiveCompare(column!) == .orderedSame })
            }
            if one == nil && cards.isEmpty { return nil }   // filtered listing: only boards with a match
            o["columns"] = b.columns.map(\.name)
            o["cards"] = cards.map { i, c in
                var d: [String: Any] = ["position": 1 + b.cards[..<i].filter { $0.status == c.status }.count, "id": c.id.uuidString, "title": c.title,
                                        "column": Self.orNull(colName(c.status)), "priority": ["low", "medium", "high"][c.priority.rawValue]]
                if !c.tags.isEmpty { d["tags"] = c.tags }
                if !c.agents.isEmpty { d["agents"] = c.agents.map { ["name": $0.name, "model": $0.model, "effort": $0.effort].filter { !$0.value.isEmpty } } }
                if let due = c.due { d["due"] = Self.iso(due) }
                if one != nil && !c.notes.isEmpty { d["notes"] = c.notes }   // notes only for one board
                return d
            }
            return o
        }
        let sel: Any = boards.isEmpty ? NSNull() : boards[(try? boardIndex(nil)) ?? 0].id.uuidString
        return Self.json(["selected": sel, "boards": out])
    }

    private mutating func addBoard(_ a: [String: Any]) throws -> String {
        let parent = try (a["parent"] as? String).map { boards[try boardIndex($0)] }
        if parent?.parent != nil { throw MCPError("phases cannot have phases: pass the top-level board") }
        var b = Board(name: a["name"] as? String ?? "")
        if let names = a["columns"] as? [String], !names.isEmpty {
            b.columns = names.enumerated().map { Column(name: $1, color: ColumnColor.allCases[$0 % ColumnColor.allCases.count]) }
        } else if let parent { b.columns = parent.columns }
        b.parent = parent?.id
        if let r = a["repo"] as? String, !r.isEmpty {
            if parent != nil { throw MCPError("repo is set on the top-level board (its phases share it)") }
            b.repo = try Self.repo(r)
        }
        b.cards = try (a["cards"] as? [[String: Any]] ?? []).map { try Self.check("add_card", $0); return try makeCard($0, b) }
        boards.append(b)
        return Self.json(["id": b.id.uuidString])
    }

    private func export(_ a: [String: Any]) throws -> String {
        let b = boards[try boardIndex(a["board"] as? String)], path = NSString(string: a["path"] as? String ?? "").expandingTildeInPath
        let f = BoardIO.Format(rawValue: a["format"] as? String ?? "json")!   // enum already checked by `check`
        if FileManager.default.fileExists(atPath: path), a["overwrite"] as? Bool != true { throw MCPError("\(path) exists (pass overwrite=true)") }
        let tab = a["with_phases"] as? Bool == true ? [b] + boards.filter { $0.parent == b.id } : [b]
        try BoardIO.data(tab, as: f).write(to: URL(fileURLWithPath: path), options: .atomic)
        return path
    }

    private mutating func importBoard(_ a: [String: Any]) throws -> String {
        let path = NSString(string: a["path"] as? String ?? "").expandingTildeInPath
        guard let d = FileManager.default.contents(atPath: path), var tab = BoardIO.decode(d) else { throw MCPError("not an Alvéa board file") }
        for j in tab.indices { for i in tab[j].cards.indices { tab[j].cards[i].id = UUID() } }   // fresh ids: the same file can be imported twice
        boards += tab
        return Self.json(["id": tab[0].id.uuidString])
    }
}
