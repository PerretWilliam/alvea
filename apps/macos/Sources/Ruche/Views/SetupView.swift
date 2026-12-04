import SwiftUI

/// Quick setup, shown at the first launch (and from the Ruche menu): connect the AIs, open at login, where the data lives.
struct SetupView: View {
    @ObservedObject var store: Store
    let onDone: () -> Void
    private enum Claude { case checking, missing, off, on, failed }
    @State private var claude = Claude.checking
    @State private var atLogin = Setup.atLogin
    @State private var copied = false
    private var addMCP: String { "npx -y add-mcp \(Setup.mcpURL) -g" }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                BrandMark(size: 22)
                Text("Configuration rapide").font(.inter(17, .semibold)).padding(.top, 6)
                Text("Trois réglages pour que tes agents IA travaillent dans Ruche. Tout reste modifiable plus tard.")
                    .foregroundStyle(.secondary)
            }
            step(1, "Connecter tes IA", "Elles lisent tes tableaux et proposent des cartes via le serveur MCP intégré à Ruche.") {
                HStack(spacing: 8) {
                    AgentIcon(name: "claude").frame(width: 16, height: 16)
                    Text("Claude Code")
                    Spacer()
                    switch claude {
                    case .checking: ProgressView().controlSize(.small)
                    case .on: Label("Connecté", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .missing: Text("Non installé").foregroundStyle(.secondary)
                    case .off, .failed:
                        if claude == .failed { Text("Échec").foregroundStyle(.red) }
                        Button("Connecter") { connect() }.primaryAction()
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: "sparkles").foregroundStyle(.secondary).frame(width: 16)
                    Text("Codex, Cursor, Gemini…")
                    Spacer()
                    Button(copied ? "Copiée" : "Copier la commande") {
                        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(addMCP, forType: .string); copied = true
                    }.secondaryAction()
                }
                Text(addMCP).font(.mono(11)).foregroundStyle(.tertiary).textSelection(.enabled)
            }
            step(2, "Toujours disponible", "Fenêtre fermée, Ruche reste dans la barre des menus pour que tes IA y accèdent.") {
                Toggle("Ouvrir Ruche à la connexion", isOn: $atLogin)
                    .onChange(of: atLogin) {
                        do { try Setup.setAtLogin(atLogin) }
                        catch { store.notify("Ouverture à la connexion impossible : \(error.localizedDescription)"); atLogin = Setup.atLogin }
                    }
            }
            step(3, "Tes données", "Un simple fichier boards.json, dans le dossier de ton choix (iCloud Drive pour le synchroniser).") {
                HStack(spacing: 8) {
                    Text((store.dir.path as NSString).abbreviatingWithTildeInPath).font(.mono(11)).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Changer…") { BoardIO.chooseFolder(current: store.dir).map(store.move(to:)) }.secondaryAction()
                }
            }
            HStack {
                Spacer()
                Button("C'est parti", action: onDone).primaryAction().keyboardShortcut(.defaultAction)
            }
        }
        .font(.inter(13))
        .padding(24).frame(width: 500)
        .task { claude = await Setup.claude("mcp get ruche").map { $0 == 0 ? .on : .off } ?? .missing }
    }

    private func connect() {
        claude = .checking
        Task {
            let r = await Setup.claude("mcp add --scope user --transport http ruche \(Setup.mcpURL)")
            claude = r == nil ? .missing : r == 0 ? .on : .failed
        }
    }

    private func step<C: View>(_ n: Int, _ title: String, _ text: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)").font(.brand(13)).foregroundStyle(.white).frame(width: 22, height: 22).background(Color.honey, in: .circle)
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.inter(14, .semibold))
                Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                content()
            }
        }
    }
}
