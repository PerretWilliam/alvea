import SwiftUI

// Only the card list scrolls, never the page.
struct ColumnView: View {
    let column: Column
    let isDone: Bool
    let canDelete: Bool
    let onRename: () -> Void
    let onColor: (ColumnColor) -> Void
    let onDeleteColumn: () -> Void
    let onClear: () -> Void
    let cards: [Card]
    let dragging: Card?
    let gap: Int?        // the dragged card is over this column: its landing index among the other cards
    let highlighted: Bool
    let moveTargets: [MoveTarget]
    let onMoveToBoard: (Card, UUID) -> Void
    let onOpen: (Card) -> Void
    let onEdit: (Card) -> Void
    let onAdd: () -> Void
    let onFrame: (CGRect) -> Void
    let onCardFrame: (UUID, CGRect) -> Void
    let onDrag: (Card, CGPoint) -> Void
    let onDrop: (Card, CGPoint) -> Void
    @Environment(\.colorScheme) private var scheme
    private var tint: Color { column.color.color }

    /// The cards as shown: while a card is dragged over this column, it sits at its landing index (drawn as an empty
    /// slot, so the others make room); a card dragged out of this column stays in place, collapsed.
    private var shown: [Card] {
        guard let d = dragging, let gap else { return cards }
        var l = cards.filter { $0.id != d.id }
        l.insert(d, at: min(gap, l.count))
        return l
    }
    private var placeholder: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
            .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Circle().fill(tint).frame(width: 8, height: 8)
                Text(column.name).font(.mono(13, .bold)).foregroundStyle(tint)
                Text("\(cards.count)").font(.inter(11, .semibold)).foregroundStyle(tint)
                    .padding(.horizontal, 6).background(tint.opacity(0.18), in: Capsule())
                Spacer()
                Button(action: onAdd) { Image(systemName: "plus") }
                    .buttonStyle(.borderless).foregroundStyle(tint).help("Ajouter une carte dans « \(column.name) »")
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .contentShape(Rectangle())
            .contextMenu {
                Button("Renommer…", action: onRename)
                Menu("Couleur") {
                    ForEach(ColumnColor.allCases) { c in Button(c.label) { onColor(c) } }
                }
                Divider()
                if isDone { Button("Vider la colonne", role: .destructive, action: onClear) }
                Button("Supprimer la colonne", role: .destructive, action: onDeleteColumn).disabled(!canDelete)
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(shown) { card in
                        let isDragged = card.id == dragging?.id
                        CardView(card: card, isDone: isDone)
                            .transition(.scale(scale: 0.96).combined(with: .opacity))
                            .opacity(isDragged ? 0 : 1)
                            .overlay { if isDragged && gap != nil { placeholder } }
                            // dragged elsewhere: collapsed but kept, its view carries the drag gesture
                            .frame(height: isDragged && gap == nil ? 0 : nil, alignment: .top).clipped()
                            .padding(.bottom, isDragged && gap == nil ? -8 : 0)
                            .pointerStyle(dragging != nil ? .grabActive : .grabIdle)
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("board")) } action: { onCardFrame(card.id, $0) }
                            .onTapGesture { onOpen(card) }
                            .contextMenu {
                                Button("Modifier…") { onEdit(card) }
                                if !moveTargets.isEmpty {
                                    Menu("Déplacer vers…") {
                                        ForEach(moveTargets) { t in
                                            if t.phases.isEmpty { Button(t.name) { onMoveToBoard(card, t.id) } }
                                            else {
                                                Menu(t.name) {
                                                    if t.general { Button("Général") { onMoveToBoard(card, t.id) } }
                                                    ForEach(t.phases) { p in Button(p.name) { onMoveToBoard(card, p.id) } }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .named("board"))
                                .onChanged { onDrag(card, $0.location) }
                                .onEnded { onDrop(card, $0.location) })
                    }
                }
                .padding([.horizontal, .bottom], 12)
                .animation(.snappy(duration: 0.25), value: shown.map(\.id))
                .animation(.snappy(duration: 0.25), value: gap)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tint.opacity(highlighted ? (scheme == .dark ? 0.28 : 0.2) : (scheme == .dark ? 0.16 : 0.09)), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.easeOut(duration: 0.15), value: highlighted)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("board")) } action: { onFrame($0) }
    }
}
