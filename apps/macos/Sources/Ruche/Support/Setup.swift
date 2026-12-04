import Foundation
import ServiceManagement

/// What the quick setup does outside the app (UI glue, not unit tested).
@MainActor enum Setup {
    /// The user's `claude` CLI through a login shell (their PATH: ~/.local/bin, Homebrew, npm). nil: claude not installed.
    static func claude(_ args: String) async -> Int32? {
        await Task.detached {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/zsh")
            p.arguments = ["-lc", "command -v claude >/dev/null || exit 127; claude \(args)"]
            p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return nil }
            p.waitUntilExit()
            return p.terminationStatus == 127 ? nil : p.terminationStatus
        }.value
    }

    static var mcpURL: String { "http://localhost:\(MCPHTTP.port)/mcp" }

    /// Open at login (a login item): the MCP server is there as soon as the Mac starts.
    static var atLogin: Bool { SMAppService.mainApp.status == .enabled }
    static func setAtLogin(_ on: Bool) throws { try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
}
