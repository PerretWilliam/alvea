import SwiftUI

/// "À propos": icon, name, version, links and the changelog (CHANGELOG.md, copied into the bundle by build.sh).
struct AboutView: View {
    private let info = Bundle.main.infoDictionary ?? [:]
    private var name: String { info["CFBundleName"] as? String ?? "Alvéa" }
    private var version: String { info["CFBundleShortVersionString"] as? String ?? "dev" }
    private let changelog = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        .map { $0.replacingOccurrences(of: "# Changelog\n", with: "") } ?? "Le changelog est ajouté par build.sh."
    private let repo = "PerretWilliam/alvea"

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
                Text(name).font(.display(28)).foregroundStyle(.honeyGradient)
                Text("Version \(version)").font(.sans(13)).foregroundStyle(.secondary).textSelection(.enabled)
                Text("Le tableau de tes agents IA : ils proposent, tu valides.")
                    .font(.sans(13)).foregroundStyle(.secondary).padding(.top, 2)
                HStack(spacing: 16) {
                    Link("GitHub", destination: GitHub.url(repo))
                    Link("Versions", destination: URL(string: "https://github.com/\(repo)/releases")!)
                    Link("Signaler un problème", destination: URL(string: "https://github.com/\(repo)/issues/new")!)
                }
                .font(.sans(12)).padding(.top, 6)
                Text("Serveur MCP : http://localhost:\(String(MCPHTTP.port))/mcp")
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.tertiary).textSelection(.enabled).padding(.top, 2)
            }
            .padding(24)
            Divider()
            ScrollView {
                MarkdownView(text: changelog, repo: repo)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(20)
            }
        }
        .font(.sans(13))
        .frame(width: 460, height: 560)
    }
}
