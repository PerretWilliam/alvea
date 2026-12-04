import SwiftUI

/// Popover listing what is due, across every open board. A row opens its card.
struct AgendaPanel: View {
    let boards: [Board]
    let onOpen: (Agenda.Item) -> Void

    var body: some View {
        let sections = Agenda.sections(boards)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 4) {
                if sections.isEmpty { Text("Aucune échéance en cours.").foregroundStyle(.secondary).padding(8) }
                ForEach(sections, id: \.group) { s in
                    Text(s.group.rawValue).font(.inter(12, .medium)).foregroundStyle(s.group == .late ? .red : .secondary)
                        .padding(EdgeInsets(top: 8, leading: 8, bottom: 2, trailing: 8))
                    ForEach(s.items) { row($0, late: s.group == .late) }
                }
            }
            .padding(8)
        }
        .frame(width: 360, height: 440)
        // The popover would otherwise inherit the header's glass / circle / large button style.
        .buttonStyle(.plain).controlSize(.regular)
    }

    private func row(_ item: Agenda.Item, late: Bool) -> some View {
        Button { onOpen(item) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Circle().fill(item.card.priority.color).frame(width: 7, height: 7)
                    .accessibilityLabel("Priorité \(item.card.priority.label)")
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.card.title).font(.mono(12, .medium)).lineLimit(2)
                    Text(item.place).font(.inter(11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(item.due.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))))
                    .font(.inter(11)).foregroundStyle(late ? .red : .secondary)
            }
            .padding(.horizontal, 8).padding(.vertical, 5).contentShape(.rect)
        }
    }
}
