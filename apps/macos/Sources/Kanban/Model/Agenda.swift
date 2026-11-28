import Foundation

/// The "Échéances" list: every unfinished dated card of the open boards and their phases, soonest first, grouped by how soon.
enum Agenda {
    struct Item: Identifiable {
        let card: Card, due: Date, board: UUID, place: String   // place = "Board" or "Board › Phase"
        var id: UUID { card.id }
    }
    enum Group: String, CaseIterable { case late = "En retard", today = "Aujourd'hui", week = "7 prochains jours", later = "Plus tard" }

    /// Empty groups are left out. A closed tab hides its cards, and those of its phases.
    static func sections(_ boards: [Board], now: Date = .now, calendar: Calendar = .current) -> [(group: Group, items: [Item])] {
        let items = boards.flatMap { b -> [Item] in
            let root = b.parent.flatMap { p in boards.first { $0.id == p } }
            guard (root ?? b).closed != true else { return [] }
            let place = root.map { "\($0.name) › \(b.name)" } ?? b.name
            return b.cards.compactMap { c in
                guard let due = c.due, !b.isDone(c.status) else { return nil }
                return Item(card: c, due: due, board: b.id, place: place)
            }
        }.sorted { $0.due < $1.due }

        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!, afterWeek = calendar.date(byAdding: .day, value: 8, to: today)!
        func group(_ d: Date) -> Group { d < today ? .late : d < tomorrow ? .today : d < afterWeek ? .week : .later }
        return Group.allCases.compactMap { g in
            let found = items.filter { group($0.due) == g }
            return found.isEmpty ? nil : (g, found)
        }
    }
}
