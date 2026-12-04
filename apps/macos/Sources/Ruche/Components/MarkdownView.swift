import SwiftUI

struct MarkdownView: View {
    let text: String
    var repo: String? = nil   // set: `#123` links to that issue / PR
    var onToggle: ((Int) -> Void)? = nil   // set: checklist items are checkboxes (n = item index, as in `Checklist`)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            let blocks = MarkdownBlock.parse(text)
            ForEach(Array(blocks.enumerated()), id: \.offset) { k, b in
                switch b {
                case .heading(let n, let s): Text(md(s)).font(.inter([17, 15, 13][n - 1], .semibold)).padding(.top, 4)
                case .item(let d, let mark, let s):
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if let onToggle, mark == "☐" || mark == "☑" {
                            let done = mark == "☑"
                            Button { onToggle(blocks[..<k].filter(\.isTask).count) } label: {
                                Image(systemName: done ? "checkmark.square.fill" : "square").foregroundStyle(done ? Color.honey : .secondary)
                            }
                            .buttonStyle(.plain)
                            Text(md(s)).strikethrough(done).foregroundStyle(done ? .secondary : .primary)
                        } else { Text(mark).foregroundStyle(.secondary); Text(md(s)) }
                    }
                    .padding(.leading, CGFloat(d) * 14)
                case .quote(let d, let s):   // one bar per level
                    HStack(spacing: 7) {
                        ForEach(0..<d, id: \.self) { _ in Rectangle().fill(.quaternary).frame(width: 3) }
                        Text(md(s)).foregroundStyle(.secondary)
                    }.fixedSize(horizontal: false, vertical: true)
                case .code(let s):
                    Text(s).font(.mono(12)).frame(maxWidth: .infinity, alignment: .leading).padding(8)
                        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 8))
                case .rule: Divider()
                case .para(let s): Text(md(s))
                case .table(let rows):
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                            GridRow { ForEach(Array(row.enumerated()), id: \.offset) { _, c in Text(md(c)).fontWeight(i == 0 ? .semibold : nil) } }
                            if i == 0 && rows.count > 1 { Divider().gridCellUnsizedAxes(.horizontal) }
                        }
                    }
                    .padding(8).background(.quaternary.opacity(0.3), in: .rect(cornerRadius: 8))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
    }

    private func md(_ s: String) -> AttributedString { inlineMarkdown(repo.map { GitHub.linkIssues(s, repo: $0) } ?? s) }
}

private extension MarkdownBlock {
    var isTask: Bool { if case .item(_, let m, _) = self { m == "☐" || m == "☑" } else { false } }
}
