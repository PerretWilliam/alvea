import SwiftUI

/// Phases (sub-boards) of the current tab, under the tab strip.
struct PhaseBar: View {
    let root: Board, phases: [Board], selected: UUID
    let onSelect: (UUID) -> Void, onRename: (Board) -> Void, onDelete: (Board) -> Void, onNew: () -> Void
    let onMove: (_ phase: UUID, _ to: UUID) -> Void
    @State private var dragged: UUID?        // phase being dragged (a plain drag gesture: the others make room live)
    @State private var dragX: CGFloat = 0
    @State private var frames: [UUID: CGRect] = [:]

    /// Where the dragged phase would land: its index among the other phases (before the first one whose middle is right of the pointer).
    private var slot: Int? {
        guard let d = dragged else { return nil }
        let others = phases.filter { $0.id != d }
        return others.firstIndex { (frames[$0.id]?.midX ?? .infinity) > dragX } ?? others.count
    }
    /// Phases as shown: the dragged one already sits where it would land.
    private var shown: [Board] {
        guard let d = phases.first(where: { $0.id == dragged }), let slot else { return phases }
        var l = phases.filter { $0.id != d.id }
        l.insert(d, at: slot)
        return l
    }

    var body: some View {
        HStack(spacing: 6) {
            chip(root, label: "Général")
            ForEach(shown) { p in
                let i = phases.firstIndex { $0.id == p.id } ?? 0
                chip(p, label: p.name)
                    .opacity(p.id == dragged ? 0.5 : 1).scaleEffect(p.id == dragged ? 1.06 : 1)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("phases")) } action: { frames[p.id] = $0 }
                    .gesture(DragGesture(minimumDistance: 5, coordinateSpace: .named("phases"))
                        .onChanged { dragged = p.id; dragX = $0.location.x }
                        .onEnded { _ in
                            // movePhase puts it before/after the target depending on the side it comes from: the phase at the slot.
                            if let k = slot, k != i { onMove(p.id, phases[k].id) }
                            dragged = nil
                        })
                    .pointerStyle(dragged != nil ? .grabActive : .grabIdle)
                    .contextMenu {
                        Button("Renommer…") { onRename(p) }
                        Button("Déplacer à gauche") { onMove(p.id, phases[i - 1].id) }.disabled(i == 0)
                        Button("Déplacer à droite") { onMove(p.id, phases[i + 1].id) }.disabled(i == phases.count - 1)
                        Divider()
                        Button("Supprimer la phase", role: .destructive) { onDelete(p) }
                    }
            }
            Button(action: onNew) { Label("Phase", systemImage: "plus").font(.sans(11)) }
                .buttonStyle(.borderless).foregroundStyle(.secondary).help("Nouvelle phase")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).frame(height: 30)
        .coordinateSpace(name: "phases")
        .overlay(alignment: .bottom) { Divider() }
        .animation(.snappy(duration: 0.2), value: shown.map(\.id))
        .animation(.snappy(duration: 0.2), value: dragged)
    }

    private func chip(_ b: Board, label: String) -> some View {
        let on = b.id == selected
        // Not a Button: a button takes the mouse and the phase drag gesture would never start.
        return Text(label).font(.sans(11, on ? .medium : .regular)).lineLimit(1)
            .padding(.horizontal, 10).padding(.vertical, 3)
            .background(on ? AnyShapeStyle(Color.honey.opacity(0.18)) : AnyShapeStyle(.clear), in: .capsule)
            .foregroundStyle(on ? Color.honey : .secondary)
            .contentShape(.capsule)
            .onTapGesture { onSelect(b.id) }
            .accessibilityAddTraits(.isButton)
    }
}

/// VS Code–style strip of open boards, at the very top of the window.
struct TabBar: View {
    let boards: [Board]
    let selected: UUID
    let onSelect: (UUID) -> Void
    let onClose: (UUID) -> Void
    let onRename: (Board) -> Void
    let onRepo: (Board) -> Void
    let onExport: (UUID, BoardIO.Format) -> Void
    let onNew: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(boards) { b in
                TabItem(board: b, selected: b.id == selected, onSelect: { onSelect(b.id) },
                        onClose: { onClose(b.id) }, onRename: { onRename(b) }, onRepo: { onRepo(b) },
                        onExport: { onExport(b.id, $0) })
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
            }
            Button(action: onNew) { Image(systemName: "plus").font(.system(size: 12, weight: .medium)) }
                .buttonStyle(.borderless).foregroundStyle(.secondary).padding(.horizontal, 12)
                .help("Nouveau tableau")
            Spacer(minLength: 0)
        }
        .frame(height: 34)
        .background(.quaternary.opacity(0.35))
        .overlay(alignment: .bottom) { Divider() }
        .animation(.snappy(duration: 0.2), value: boards.map(\.id))
    }
}

private struct TabItem: View {
    let board: Board, selected: Bool
    let onSelect: () -> Void, onClose: () -> Void, onRename: () -> Void, onRepo: () -> Void, onExport: (BoardIO.Format) -> Void
    @State private var hover = false
    @State private var logo: NSImage?

    private var symbol: some View {
        Image(systemName: "rectangle.split.3x1").font(.system(size: 11)).foregroundStyle(selected ? Color.honey : .secondary)
    }

    /// Linked repo: its logo (the plain symbol while loading, or when none is found).
    @ViewBuilder private var icon: some View {
        if let logo {
            Image(nsImage: logo).resizable().scaledToFit().frame(width: 14, height: 14).clipShape(.rect(cornerRadius: 3))
        } else { symbol }
    }

    var body: some View {
        HStack(spacing: 8) {
            icon
            Text(board.name).font(.sans(12, selected ? .medium : .regular)).lineLimit(1)
                .foregroundStyle(selected ? .primary : .secondary)
            Spacer(minLength: 12)
            Button(action: onClose) { Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)) }
                .buttonStyle(.borderless).foregroundStyle(.secondary)
                .opacity(selected || hover ? 1 : 0).help("Fermer")
        }
        .padding(.horizontal, 12)
        .frame(minWidth: 140, maxWidth: 220, maxHeight: .infinity)
        .background(selected ? AnyShapeStyle(.background) : AnyShapeStyle(hover ? Color.primary.opacity(0.05) : .clear))
        .overlay(alignment: .top) { if selected { Rectangle().fill(Color.honey).frame(height: 2) } }
        .overlay(alignment: .trailing) { Rectangle().fill(.quaternary).frame(width: 1) }
        .contentShape(Rectangle())
        // Select on first click: a plain onTapGesture(count: 2) next to a single tap delays the single one
        // by the system double-click interval.
        .onTapGesture(perform: onSelect)
        .simultaneousGesture(TapGesture(count: 2).onEnded(onRename))
        .onHover { hover = $0 }
        .task(id: board.repo) {
            logo = board.repo.flatMap(RepoLogo.cached)
            if let r = board.repo, let i = await RepoLogo.current(r) { logo = i }
        }
        .contextMenu {
            Button("Renommer…", action: onRename)
            Button(board.repo == nil ? "Lier un dépôt GitHub…" : "Dépôt GitHub (\(board.repo!))…", action: onRepo)
            if let r = board.repo { Link("Ouvrir sur GitHub", destination: GitHub.url(r)) }
            Menu("Exporter l'onglet") { ForEach(BoardIO.Format.allCases, id: \.self) { f in Button("\(f.label)…") { onExport(f) } } }
            Divider()
            Button("Fermer", action: onClose)
        }
    }
}
