import Foundation
import Testing
@testable import Kanban

@Suite struct AgendaTests {
    @Test func groupsOpenDatedCards() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = cal.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 15))!
        func card(_ title: String, _ days: Double?, _ status: String = "todo") -> Card {   // days from today at 00:00
            Card(title: title, due: days.map { cal.startOfDay(for: now).addingTimeInterval($0 * 86400) }, status: status)
        }
        let main = Board(name: "Main", cards: [card("later", 8), card("week7", 7.9), card("today", 0), card("undated", nil), card("done", -3, "done")])
        var phase = Board(name: "P", cards: [card("late", -0.1), card("week1", 1)]); phase.parent = main.id
        var closed = Board(name: "Closed", cards: [card("hidden", 0)]); closed.closed = true
        var hidden = Board(name: "HiddenPhase", cards: [card("hidden too", 0)]); hidden.parent = closed.id
        let single = Board(name: "Single", columns: [Column(id: "only", name: "Only", color: .gray)], cards: [card("one column", 0.5, "only")])

        let s = Agenda.sections([main, phase, closed, hidden, single], now: now, calendar: cal)
        #expect(s.map(\.group) == [.late, .today, .week, .later])
        #expect(s.map { $0.items.map(\.card.title) } == [["late"], ["today", "one column"], ["week1", "week7"], ["later"]])
        #expect(s[0].items[0].place == "Main › P" && s[0].items[0].board == phase.id && s[1].items[0].place == "Main")
        #expect(s[0].items[0].id == phase.cards[0].id)
        #expect(Agenda.sections([Board(name: "Empty")]).isEmpty)
    }
}
