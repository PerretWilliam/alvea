import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: Store   // owned by the app: it (and the MCP server) outlive the window
    @Environment(\.undoManager) private var undoManager
    @State private var sheet: Sheet?
    @State private var detailID: UUID?
    @FocusState private var searchFocused: Bool
    @State private var cardToDelete: Card?
    @State private var showFilter = false
    @State private var showAgenda = false
    @State private var jumpTo: UUID?    // card to open once the tab switch (agenda) has happened
    // Custom drag (system drag-and-drop keeps a "flying" preview for ~0.5s after release)
    @State private var dragging: Card?
    @State private var dragPoint = CGPoint.zero
    @State private var frames: [String: CGRect] = [:]
    @State private var cardFrames: [UUID: CGRect] = [:]
    @State private var confirmClear = false
    @State private var confirmDelete = false

    private var board: Board { store.board }
    private func isDone(_ columnID: String) -> Bool { board.isDone(columnID) }

    enum Sheet: Identifiable {
        case edit(Card), new, review, repo(Board), name(title: String, text: String, apply: (String) -> Void)
        var id: String {
            switch self { case .edit(let c): "edit-\(c.id)"; case .new: "new"; case .review: "review"; case .repo(let b): "repo-\(b.id)"; case .name(let t, _, _): "name-\(t)" }
        }
    }

    @AppStorage("setupDone") private var setupDone = false

    var body: some View {
        Group { if store.topBoards.isEmpty { welcome } else { main } }
            .sheet(isPresented: Binding(get: { !setupDone }, set: { if !$0 { setupDone = true } })) {   // first launch, or the Alvéa menu
                SetupView(store: store) { setupDone = true }.tint(.honey)
            }
            .toolbar { toolbarItems }
            .onChange(of: undoManager, initial: true) { store.undoManager = undoManager }
            // Window open: a normal app in the Dock. Closed: Alvéa keeps running in the menu bar (the MCP server with it).
            .onAppear { NSApp.setActivationPolicy(.regular); NSApp.activate() }
            .onDisappear { NSApp.setActivationPolicy(.accessory) }
            .coordinateSpace(name: "board")
            .pointerStyle(dragging != nil ? .grabActive : nil)
            .overlay {
                if let card = dragging {
                    CardView(card: card, isDone: isDone(card.status))
                        .frame(width: max((frames[card.status]?.width ?? 300) - 24, 100))
                        .scaleEffect(1.03).rotationEffect(.degrees(1.5))
                        .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
                        .position(dragPoint)
                        .allowsHitTesting(false)
                        .transition(.scale(scale: 0.96).combined(with: .opacity))
                }
            }
            .overlay(alignment: .bottom) {
                if let e = store.saveError {   // stays until a save works again: changes are only in memory meanwhile
                    Label("Échec de l'enregistrement : \(e)", systemImage: "exclamationmark.triangle.fill")
                        .font(.sans(13, .medium)).foregroundStyle(.white).lineLimit(2)
                        .padding(.horizontal, 14).padding(.vertical, 9).background(.red, in: .capsule).padding(.bottom, 22)
                } else if let t = store.toast { ToastView(toast: t).padding(.bottom, 22).transition(.move(edge: .bottom).combined(with: .opacity)) }
            }
            .animation(.snappy(duration: 0.2), value: dragging != nil)
            .background {   // a touch of honey from the top, over the window's own background
                ZStack { Rectangle().fill(.background); LinearGradient(colors: [Color.honey.opacity(0.07), .clear], startPoint: .top, endPoint: .center) }
                    .ignoresSafeArea()
            }
            .font(.sans(13))
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .edit(let card):
                    EditView(card: card, allTags: store.allTags, columns: board.columns,
                             isNew: !board.cards.contains { $0.id == card.id },
                             onSave: store.upsert)
                case .new:
                    TemplatesView { store.add($0) }
                case .review:
                    ReviewView(store: store)
                case .repo(let b):
                    NameSheet(title: "Dépôt GitHub de « \(b.name) »", text: b.repo ?? "", allowEmpty: true) { store.setRepo(b.id, $0) }
                case .name(let title, let text, let apply):
                    NameSheet(title: title, text: text, onSave: apply)
                }
            }
            .confirmationDialog("Supprimer la carte « \(cardToDelete?.title ?? "") » ?", isPresented: Binding(get: { cardToDelete != nil }, set: { if !$0 { cardToDelete = nil } }), presenting: cardToDelete) { c in
                Button("Supprimer", role: .destructive) { store.delete(c.id) }
            }
            .confirmationDialog("Supprimer toutes les cartes de « \(board.columns.last?.name ?? "") » ?", isPresented: $confirmClear) {
                Button("Supprimer", role: .destructive) { store.clearLastColumn() }
            }
            .confirmationDialog("Supprimer \(board.parent == nil ? "le tableau" : "la phase") « \(board.name) » ?", isPresented: $confirmDelete) {
                Button("Supprimer", role: .destructive) { store.remove(store.selected) }
            } message: { Text(board.parent == nil && !store.phases.isEmpty ? "Ses phases, colonnes et cartes seront supprimées." : "Ses colonnes et ses cartes seront supprimées.") }
            .onChange(of: store.selected) { detailID = jumpTo; jumpTo = nil }
    }

    /// "N to review" pill: opens the diff of what an AI client proposed.
    @ViewBuilder private var reviewButton: some View {
        if let p = store.proposal {
            Button { sheet = .review } label: {
                HStack(spacing: 6) {
                    ActorIcon(actor: p.actor).frame(width: 14, height: 14)
                    Text("\(store.review.count) à valider").font(.sans(12, .medium))
                }
                .padding(.horizontal, 6).contentShape(.rect)
            }
            .help("Revoir les modifications proposées par \(Toast.actorName(p.actor))")
        }
    }

    private var welcome: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 128, height: 128)
            (Text("Bienvenue dans ").foregroundStyle(.primary) + Text("Alvéa").foregroundStyle(.honeyGradient)).font(.display(30))
            Text("Le tableau de vos agents IA : ils planifient et avancent leurs cartes, vous validez chaque modification.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 420)
            HStack(spacing: 10) {
                Button { sheet = .new } label: { Label("Nouveau tableau", systemImage: "plus").padding(.horizontal, 6) }
                    .primaryAction().keyboardShortcut("n")
                Button { if let t = BoardIO.importBoard() { store.add(t) } } label: { Label("Importer", systemImage: "square.and.arrow.down").padding(.horizontal, 6) }
                    .secondaryAction()
            }
            .controlSize(.large).padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var main: some View {
        VStack(spacing: 0) {
            TabBar(boards: store.topBoards, selected: store.rootID,
                   onSelect: { store.selected = $0 }, onClose: { store.close($0) },
                   onRename: { b in sheet = .name(title: "Renommer le tableau", text: b.name) { store.rename(b.id, $0) } },
                   onRepo: { sheet = .repo($0) },
                   onExport: { BoardIO.export(store.tab($0), as: $1) },
                   onNew: { sheet = .new })
            if let root = store.boards.first(where: { $0.id == store.rootID }) {
                PhaseBar(root: root, phases: store.phases, selected: store.selected,
                         onSelect: { store.selected = $0 },
                         onRename: { b in sheet = .name(title: "Renommer la phase", text: b.name) { store.rename(b.id, $0) } },
                         onDelete: { store.remove($0.id) },
                         onNew: { sheet = .name(title: "Nouvelle phase", text: "") { store.addPhase($0) } },
                         onMove: { store.movePhase($0, to: $1) })
            }
            // The card panel sits beside the columns (they shrink) so no column is ever hidden under it.
            HStack(alignment: .top, spacing: 0) {
                HStack(spacing: 14) {
                    ForEach(board.columns) { col in
                        ColumnView(column: col, isDone: isDone(col.id), canDelete: board.columns.count > 1,
                                   onRename: { sheet = .name(title: "Renommer la colonne", text: col.name) { store.renameColumn(col.id, $0) } },
                                   onColor: { store.recolorColumn(col.id, $0) },
                                   onDeleteColumn: { store.deleteColumn(col.id) },
                                   onClear: { confirmClear = true },
                                   cards: cards(in: col.id),
                                   dragging: dragging, gap: dragging.flatMap { slot($0, dragPoint) }.flatMap { $0.column == col.id ? $0.index : nil },
                                   highlighted: dragging != nil && column(at: dragPoint) == col.id,
                                   moveTargets: store.moveTargets,
                                   onMoveToBoard: { store.move($0, toBoard: $1) },
                                   onOpen: { detailID = $0.id },
                                   onEdit: { sheet = .edit($0) },
                                   onAdd: { sheet = .edit(Card(status: col.id)) },
                                   onFrame: { frames[col.id] = $0 },
                                   onCardFrame: { cardFrames[$0] = $1 },
                                   onDrag: { card, point in dragging = card; dragPoint = point },
                                   onDrop: { card, point in
                                       if let (to, i) = slot(card, point) {
                                           let rest = cards(in: to).filter { $0.id != card.id }
                                           let same = to == card.status && cards(in: to).firstIndex { $0.id == card.id } == i
                                           if !same { store.drop(card, to: to, before: i < rest.count ? rest[i].id : nil) }
                                       }
                                       dragging = nil
                                   })
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }
                    Button { sheet = .name(title: "Nouvelle colonne", text: "") { store.addColumn($0) } } label: {
                        Image(systemName: "plus").foregroundStyle(.secondary).frame(width: 34).frame(maxHeight: .infinity)
                            .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(.plain).help("Ajouter une colonne")
                }
                .padding(EdgeInsets(top: 12, leading: 14, bottom: 14, trailing: 14))
                .frame(maxHeight: .infinity)
                .id(store.selected)  // fresh subtree per tab: no card/column transitions between boards
                if let c = detailCard {
                    CardDetail(card: c, column: board.columns.first { $0.id == c.status }, isDone: isDone(c.status), repo: store.repo, onToggleTask: { store.toggleTask(c.id, $0) },
                               onEdit: { sheet = .edit(c) }, onDelete: { cardToDelete = c }, onClose: { detailID = nil })
                        .padding(EdgeInsets(top: 12, leading: 0, bottom: 14, trailing: 14)).transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.25), value: detailID)
        }
    }

    private func exportButtons(_ tab: [Board]) -> some View {
        ForEach(BoardIO.Format.allCases, id: \.self) { f in Button("\(f.label)…") { BoardIO.export(tab, as: f) } }
    }

    private var detailCard: Card? { detailID.flatMap { id in board.cards.first { $0.id == id } } }

    /// Window toolbar (the title bar space we already pay for): no separate header row.
    /// Left: the brand. Right, one glass group per role: what waits for you (review), how you look at the board (filter, due dates),
    /// the board itself (GitHub, projects, export, delete), creating (new card), then search, last as on every Mac app.
    @ToolbarContentBuilder private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .navigation) { BrandMark().padding(.horizontal, 6) }
            .sharedBackgroundVisibility(.hidden)
        ToolbarSpacer(.flexible)
        if store.proposal != nil {
            ToolbarItem(placement: .primaryAction) { reviewButton }
            ToolbarSpacer(.fixed, placement: .primaryAction)
        }
        ToolbarItemGroup(placement: .primaryAction) {
            let active = store.filter.hasChips
            Button { showFilter = true } label: { bar("line.3.horizontal.decrease", active ? .honey : .primary) }
                .help("Filtrer").disabled(store.topBoards.isEmpty)
                .popover(isPresented: $showFilter, arrowEdge: .bottom) {
                    FilterPanel(filter: $store.filter.priority, tag: $store.filter.tag, agent: $store.filter.agent, tags: store.allTags, agents: store.allAgents)
                }
            Button { showAgenda = true } label: { bar("calendar") }
                .help("Échéances").disabled(store.topBoards.isEmpty)
                .popover(isPresented: $showAgenda, arrowEdge: .bottom) { AgendaPanel(boards: store.boards, onOpen: open) }
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            if let r = store.repo {
                Button { NSWorkspace.shared.open(GitHub.url(r)) } label: {   // a Button like its neighbours: a Link drew its own capsule
                    Image(nsImage: AgentIcon.logo("github")!).renderingMode(.template).resizable().scaledToFit().frame(width: 17, height: 17)
                        .foregroundStyle(.primary).frame(width: 30, height: 30).contentShape(.rect)
                }
                .help("Ouvrir \(r) sur GitHub")
            }
            Menu {   // the board and the projects: one menu, the delete last and in red
                Section("Projets") {
                    ForEach(store.allTopBoards) { b in
                        Button { store.reopen(b.id) } label: {
                            if b.id == store.rootID && b.closed != true { Label(b.name, systemImage: "checkmark") }
                            else { Text(b.closed == true ? "\(b.name) · fermé" : b.name) }
                        }
                    }
                    Button("Nouveau tableau…") { sheet = .new }
                    Button("Dossier des données…") { BoardIO.chooseFolder(current: store.dir).map(store.move(to:)) }
                }
                if !store.topBoards.isEmpty {
                    Section("Ce tableau") {
                        let root = store.rootID
                        if store.phases.isEmpty {
                            Menu("Exporter") { exportButtons(store.tab(root)) }
                        } else {   // a tab with phases: this phase, or the whole tab
                            Menu("Exporter la phase") { exportButtons([board]) }
                            Menu("Exporter l'onglet entier") { exportButtons(store.tab(root)) }
                        }
                        Button("Supprimer \(board.parent == nil ? "le tableau" : "la phase")…", role: .destructive) { confirmDelete = true }
                    }
                }
            } label: { bar("square.stack") }
                .menuIndicator(.hidden)
                .help("Projets et tableau")
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button { sheet = .edit(Card(status: board.columns[0].id)) } label: { bar("plus", .honey) }
                .help("Nouvelle carte").keyboardShortcut("n").disabled(store.topBoards.isEmpty)
        }
        ToolbarSpacer(.fixed, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Rechercher", text: $store.filter.query).textFieldStyle(.plain).focused($searchFocused)
                if !store.filter.query.isEmpty {
                    Button { store.filter.query = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain).foregroundStyle(.secondary)
                }
                Button("") { searchFocused = true }.keyboardShortcut("f").opacity(0).frame(width: 0)
                // ⌘1…⌘9: tabs; ⌥⌘← / ⌥⌘→: move the open card one column
                ForEach(Array(store.topBoards.prefix(9).enumerated()), id: \.element.id) { i, b in
                    Button("") { store.selected = b.id }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)"))).opacity(0).frame(width: 0)
                }
                Button("") { moveOpenCard(-1) }.keyboardShortcut(.leftArrow, modifiers: [.command, .option]).opacity(0).frame(width: 0)
                Button("") { moveOpenCard(1) }.keyboardShortcut(.rightArrow, modifiers: [.command, .option]).opacity(0).frame(width: 0)
            }
            .padding(.horizontal, 10).frame(width: 200, height: 30)
        }
    }

    private func open(_ item: Agenda.Item) {
        showAgenda = false
        if item.board == store.selected { detailID = item.card.id } else { jumpTo = item.card.id; store.selected = item.board }
    }

    private func bar(_ name: String, _ tint: Color = .primary) -> some View {
        Image(systemName: name).font(.system(size: 14, weight: .medium)).foregroundStyle(tint).frame(width: 34, height: 30).contentShape(.rect)
    }

    private func column(at p: CGPoint) -> String? {
        let ids = Set(board.columns.map(\.id))
        return frames.first { ids.contains($0.key) && $0.value.contains(p) }?.key
    }

    private func moveOpenCard(_ step: Int) {
        guard let c = detailCard, let i = board.columns.firstIndex(where: { $0.id == c.status }),
              board.columns.indices.contains(i + step) else { return }
        store.drop(c, to: board.columns[i + step].id, before: nil)
    }

    /// Where a dragged card would land: its column and its index among that column's other cards
    /// (before the first one whose middle is below the point). Drives both the open gap while dragging and the drop.
    private func slot(_ card: Card, _ p: CGPoint) -> (column: String, index: Int)? {
        guard let to = column(at: p) else { return nil }
        let rest = cards(in: to).filter { $0.id != card.id }
        return (to, rest.firstIndex { (cardFrames[$0.id]?.midY ?? .infinity) > p.y } ?? rest.count)
    }

    private func cards(in column: String) -> [Card] {
        board.cards   // manual order = array order (drag to reorder; AI clients set it too)
            .filter { $0.status == column && store.filter.matches($0) }
    }
}
