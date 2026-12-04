import SwiftUI

@main struct RucheApp: App {
    @NSApplicationDelegateAdaptor private var app: AppDelegate

    var body: some Scene {
        // A WindowGroup, not a Window: closing a Window scene quits the app whatever the delegate says, and Ruche must stay up.
        WindowGroup("", id: "main") {
            ContentView()
                .tint(.honey)
                .environmentObject(app.store)
                .environment(\.locale, Locale(identifier: "fr_FR"))
                .frame(minWidth: 760, minHeight: 440)
                .toolbar(removing: .title)
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1100, height: 700)
        .commands {
            CommandGroup(replacing: .newItem) {}   // one window only: no "New Window" (⌘N is "new card")
            CommandGroup(replacing: .appInfo) {
                AboutButton()
                Button("Configuration rapide…") { UserDefaults.standard.set(false, forKey: "setupDone") }   // ContentView shows it
            }
        }

        Window("À propos", id: "about") { AboutView().tint(.honey) }
            .windowResizability(.contentSize).windowStyle(.hiddenTitleBar).restorationBehavior(.disabled)

        // Always there, window or not: Ruche stays running so AI clients can reach the MCP server.
        MenuBarExtra {
            MenuBarMenu(store: app.store)
        } label: {
            MenuBarIcon(store: app.store)
        }
    }
}

/// Owns the boards and the MCP server for the app's whole life (not the window's).
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let store: Store
    override init() { Fonts.register(); Legacy.migrate(); store = Store(); super.init() }   // before the Store reads its folder
    func applicationDidFinishLaunching(_ n: Notification) { MCPHTTP.start(store) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// ⌘Q, the menu bar's "Quitter Ruche", logout and shutdown quit. A quit sent by another app (e.g. a utility that makes
    /// the red button quit apps, or a script) only closes the window: Ruche stays in the menu bar so the MCP server keeps running.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let e = NSAppleEventManager.shared().currentAppleEvent, e.eventID == kAEQuitApplication,
              e.attributeDescriptor(forKeyword: kAEQuitReason) == nil,   // logout, restart, shutdown carry a reason
              let pid = e.attributeDescriptor(forKeyword: keySenderPIDAttr)?.int32Value, pid != getpid() else { return .terminateNow }
        for w in NSApp.windows where w.isVisible && w.styleMask.contains(.titled) { w.close() }
        return .terminateCancel
    }
}

private struct MenuBarMenu: View {
    @ObservedObject var store: Store
    @Environment(\.openWindow) private var openWindow
    @State private var atLogin = Setup.atLogin

    var body: some View {
        Button(store.review.isEmpty ? "Ouvrir Ruche" : "Ouvrir Ruche · \(store.review.count) à valider") {
            // bring back the window if it is only hidden or behind, else open it (never a second one)
            if let w = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) { w.makeKeyAndOrderFront(nil) }
            else { openWindow(id: "main") }
            NSApp.activate()
        }
        AboutButton()
        Divider()
        Toggle("Ouvrir à la connexion", isOn: $atLogin)
            .onChange(of: atLogin) {   // a login item: the MCP server is there as soon as the Mac starts
                do { try Setup.setAtLogin(atLogin) }
                catch { store.notify("Ouverture à la connexion impossible : \(error.localizedDescription)"); atLogin = !atLogin }
            }
        Divider()
        Button("Quitter Ruche") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

private struct AboutButton: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View { Button("À propos de Ruche") { openWindow(id: "about"); NSApp.activate() } }
}

/// Filled while an AI proposal waits for review.
private struct MenuBarIcon: View {
    @ObservedObject var store: Store
    var body: some View { Image(nsImage: Self.image(pending: !store.review.isEmpty)) }

    /// The app icon's motif (a honeycomb: 3 columns of hexagon cells, filled = cards 3 / 2 / 1) as a template image:
    /// the menu bar tints it like its neighbours. A dot at the top right while an AI proposal waits for review.
    static func image(pending: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let r: CGFloat = 2.6, dy: CGFloat = 4.8
            for (i, cards) in [3, 2, 1].enumerated() {
                let x = 9 + CGFloat(i - 1) * 4.3
                for k in 0..<3 {
                    let c = NSPoint(x: x, y: 3.2 + (i == 1 ? dy / 2 : 0) + CGFloat(k) * dy)
                    let p = NSBezierPath()
                    for v in 0..<6 {
                        let a = CGFloat(v) * .pi / 3
                        let q = NSPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
                        v == 0 ? p.move(to: q) : p.line(to: q)
                    }
                    p.close()
                    NSColor.black.withAlphaComponent(k < cards ? 1 : 0.35).setFill(); p.fill()
                }
            }
            if pending {
                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(ovalIn: NSRect(x: 11.5, y: 0, width: 7, height: 7)).fill()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSBezierPath(ovalIn: NSRect(x: 12.5, y: 1, width: 5, height: 5)).fill()
            }
            return true
        }
        img.isTemplate = true
        return img
    }
}
