import Foundation

/// Inline markdown (bold, italic, code, links) in one string; line breaks are kept.
func inlineMarkdown(_ s: String) -> AttributedString {
    (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
}

/// Block structure of card notes: headings, bullet / numbered / task lists, quotes, code blocks, rules.
/// Tables: `| a | b |` rows (the `|---|` line is skipped), no alignment. Quotes nest (`> > x`, depth = number of `>`).
enum MarkdownBlock: Equatable {
    case heading(Int, String), item(Int, String, String), quote(Int, String), code(String), rule, para(String), table([[String]])

    static func parse(_ text: String) -> [MarkdownBlock] {
        var out: [MarkdownBlock] = [], code: [String]?
        for raw in text.components(separatedBy: "\n") {
            let t = raw.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") {
                if let c = code { out.append(.code(c.joined(separator: "\n"))); code = nil } else { code = [] }
                continue
            }
            if code != nil { code!.append(raw); continue }
            let depth = raw.prefix { $0 == " " }.count / 2
            let hashes = t.prefix { $0 == "#" }.count
            let digits = t.prefix { $0.isNumber }
            if t.isEmpty { continue }
            else if t.hasPrefix("|") {
                let cells = t.trimmingCharacters(in: CharacterSet(charactersIn: "|")).components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
                if cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { ":-".contains($0) } }) { continue }   // |---|:--| separator
                if case .table(let rows)? = out.last { out[out.count - 1] = .table(rows + [cells]) } else { out.append(.table([cells])) }
            }
            else if hashes > 0, hashes <= 6, t.dropFirst(hashes).first == " " { out.append(.heading(min(hashes, 3), String(t.dropFirst(hashes + 1)))) }
            else if ["---", "***", "___"].contains(t) { out.append(.rule) }
            else if t.hasPrefix(">") {
                var q = Substring(t), depth = 0
                while q.first == ">" { depth += 1; q = q.dropFirst().drop { $0 == " " } }
                out.append(.quote(depth, String(q)))
            }
            else if let f = t.first, "-*+".contains(f), t.dropFirst().first == " " {
                let rest = String(t.dropFirst(2))
                if rest.hasPrefix("[ ] ") { out.append(.item(depth, "☐", String(rest.dropFirst(4)))) }
                else if rest.hasPrefix("[x] ") || rest.hasPrefix("[X] ") { out.append(.item(depth, "☑", String(rest.dropFirst(4)))) }
                else { out.append(.item(depth, "•", rest)) }
            }
            else if !digits.isEmpty, t.dropFirst(digits.count).hasPrefix(". ") { out.append(.item(depth, "\(digits).", String(t.dropFirst(digits.count + 2)))) }
            else { out.append(.para(t)) }
        }
        if let c = code { out.append(.code(c.joined(separator: "\n"))) }
        return out
    }
}

/// Task list items (`- [ ] x` / `- [x] x`) of card notes, in order, code blocks skipped: the same lines `MarkdownBlock.parse`
/// shows as ☐ / ☑. The checklist is just Markdown, so AI clients write and read it as notes.
enum Checklist {
    /// (line index, done) of each item.
    private static func items(_ lines: [String]) -> [(line: Int, done: Bool)] {
        var out: [(line: Int, done: Bool)] = [], code = false
        for (i, raw) in lines.enumerated() {
            let t = raw.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") { code.toggle(); continue }
            guard !code, let f = t.first, "-*+".contains(f), t.dropFirst().first == " " else { continue }
            let rest = t.dropFirst(2)
            if rest.hasPrefix("[ ] ") { out.append((i, false)) } else if rest.hasPrefix("[x] ") || rest.hasPrefix("[X] ") { out.append((i, true)) }
        }
        return out
    }

    /// Items ticked and in all; nil without a checklist.
    static func progress(_ notes: String) -> (done: Int, total: Int)? {
        let t = items(notes.components(separatedBy: "\n"))
        return t.isEmpty ? nil : (t.filter(\.done).count, t.count)
    }

    /// The notes with every item unticked: equal for two notes that differ only by ticks.
    static func unticked(_ notes: String) -> String {
        var lines = notes.components(separatedBy: "\n")
        for t in items(lines) where t.done { lines[t.line] = lines[t.line].replacingOccurrences(of: "[x] ", with: "[ ] ", options: .caseInsensitive) }
        return lines.joined(separator: "\n")
    }

    /// Ticks or unticks item `n` (0-based, in order); other text is left as is.
    static func toggle(_ notes: String, _ n: Int) -> String {
        var lines = notes.components(separatedBy: "\n")
        let t = items(lines)
        guard t.indices.contains(n) else { return notes }
        let i = t[n].line, r = lines[i].range(of: t[n].done ? "[x] " : "[ ] ", options: .caseInsensitive)!
        lines[i].replaceSubrange(r, with: t[n].done ? "[ ] " : "[x] ")
        return lines.joined(separator: "\n")
    }
}

/// One-line, readable summary of Markdown notes (the review list): checklist items as ☐ / ☑, bullets as •,
/// heading marks and code fences dropped, lines joined by " · ". Inline marks (**, `, links) stay: the view renders them.
enum NotesPreview {
    static func line(_ notes: String) -> String {
        notes.split(separator: "\n").compactMap { raw -> String? in
            var s = raw.trimmingCharacters(in: .whitespaces)
            if s.isEmpty || s.hasPrefix("```") { return nil }
            for (mark, sign) in [("- [ ] ", "☐ "), ("* [ ] ", "☐ "), ("- [x] ", "☑ "), ("- [X] ", "☑ "), ("* [x] ", "☑ "), ("- ", "• "), ("* ", "• ")]
            where s.hasPrefix(mark) { s = sign + s.dropFirst(mark.count); break }
            while s.hasPrefix("#") { s = String(s.dropFirst()) }
            return s.trimmingCharacters(in: .whitespaces)
        }.joined(separator: " · ")
    }
}
