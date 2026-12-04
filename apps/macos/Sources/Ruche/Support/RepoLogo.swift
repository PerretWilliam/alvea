import AppKit

/// Logo of a linked GitHub repo, for its tab: an icon/logo file found in the repo (read with the user's `gh`, so
/// private repos work), else the owner's avatar. Fetched once per launch; the copy in ~/Library/Caches/Ruche/logos
/// shows meanwhile (and offline).
@MainActor enum RepoLogo {
    private static var fresh: [String: Task<NSImage?, Never>] = [:]
    private static let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Ruche/logos")
    private static func file(_ repo: String) -> URL { dir.appendingPathComponent(repo.replacingOccurrences(of: "/", with: "_")) }

    /// The last logo saved, if any (instant).
    static func cached(_ repo: String) -> NSImage? { (try? Data(contentsOf: file(repo))).flatMap(NSImage.init(data:)) }

    /// The repo's current logo, downloaded once per launch (tabs share the same download); nil if it could not be fetched.
    static func current(_ repo: String) async -> NSImage? {
        if let t = fresh[repo] { return await t.value }
        let t = Task { () -> NSImage? in
            guard let d = await Task.detached(operation: { fetch(repo) }).value, let i = NSImage(data: d) else { return nil }
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? d.write(to: file(repo))
            return i
        }
        fresh[repo] = t
        return await t.value
    }

    nonisolated private static func fetch(_ repo: String) -> Data? {
        if let tree = gh("api", "repos/\(repo)/git/trees/HEAD?recursive=1", "--jq", ".tree[].path"),
           let path = GitHub.logoPath(String(decoding: tree, as: UTF8.self).split(separator: "\n").map(String.init)),
           let d = gh("api", "repos/\(repo)/contents/\(path)", "-H", "Accept: application/vnd.github.raw"), !d.isEmpty { return d }
        let owner = repo.split(separator: "/")[0]
        return try? Data(contentsOf: URL(string: "https://github.com/\(owner).png?size=64")!)
    }

    /// Runs the GitHub CLI if installed (apps from the Finder get no shell PATH).
    nonisolated private static func gh(_ args: String...) -> Data? {
        guard let bin = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"].first(where: FileManager.default.isExecutableFile) else { return nil }
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: bin); p.arguments = args
        p.standardOutput = out; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let d = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return p.terminationStatus == 0 ? d : nil
    }
}
