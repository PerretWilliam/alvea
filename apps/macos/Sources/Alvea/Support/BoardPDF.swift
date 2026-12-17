import AppKit
import CoreText

/// A4 report of one board (summary, then the cards column by column). Core Text only, so it works off the main thread.
enum BoardPDF {
    static func data(_ tab: [Board]) -> Data {
        let b = tab[0]
        let honey = NSColor(red: 0.85, green: 0.55, blue: 0.05, alpha: 1), grey = NSColor.darkGray
        let s = NSMutableAttributedString()
        func add(_ t: String, _ size: CGFloat, _ w: NSFont.Weight = .regular, _ c: NSColor = .black, before: CGFloat = 0, indent: CGFloat = 0) {
            let p = NSMutableParagraphStyle(); p.paragraphSpacingBefore = before; p.paragraphSpacing = 2
            p.firstLineHeadIndent = indent; p.headIndent = indent
            s.append(NSAttributedString(string: t + "\n", attributes: [.font: NSFont.systemFont(ofSize: size, weight: w), .foregroundColor: c, .paragraphStyle: p]))
        }
        let all = tab.flatMap(\.cards), done = tab.flatMap { t in t.cards.filter { $0.status == t.columns.last?.id } }.count
        add(b.name, 26, .heavy, honey)
        add("Rapport du \(Date().formatted(date: .long, time: .omitted)) · \(all.count) carte\(all.count > 1 ? "s" : "") · \(done) terminée\(done > 1 ? "s" : "")", 11, .regular, grey)
        for (i, b) in tab.enumerated() {
          if i > 0 { add(b.name, 20, .heavy, .black, before: 28) }
          for col in b.columns {
            let cards = b.cards.filter { $0.status == col.id }
            add("\(col.name) (\(cards.count))", 16, .bold, honey, before: 18)
            for c in cards {
                add("\(col.id == b.columns.last?.id ? "☑" : "☐")  \(c.title)", 12, .semibold, before: 8)
                let meta = ["Priorité \(c.priority.label.lowercased())", c.due.map { "échéance \(BoardIO.day($0))" }, c.tags.isEmpty ? nil : c.tags.map { "#\($0)" }.joined(separator: " "),
                            c.agents.isEmpty ? nil : c.agents.map(\.summary).joined(separator: ", ")].compactMap { $0 }.joined(separator: " · ")
                add(meta, 9.5, .regular, grey, indent: 18)
                if !c.notes.isEmpty { add(c.notes, 10, indent: 18) }
            }
          }
        }

        let page = CGRect(x: 0, y: 0, width: 595, height: 842), box = page.insetBy(dx: 50, dy: 56)
        let out = NSMutableData(), consumer = CGDataConsumer(data: out)!
        var media = page
        let ctx = CGContext(consumer: consumer, mediaBox: &media, nil)!
        let setter = CTFramesetterCreateWithAttributedString(s)
        var start = 0, n = 1
        repeat {
            ctx.beginPDFPage(nil)
            let frame = CTFramesetterCreateFrame(setter, CFRange(location: start, length: 0), CGPath(rect: box, transform: nil), nil)
            CTFrameDraw(frame, ctx)
            start += CTFrameGetVisibleStringRange(frame).length
            let foot = CTLineCreateWithAttributedString(NSAttributedString(string: "Alvéa · \(b.name) · page \(n)", attributes: [.font: NSFont.systemFont(ofSize: 8), .foregroundColor: NSColor.gray]))
            ctx.textPosition = CGPoint(x: box.minX, y: 30); CTLineDraw(foot, ctx)
            ctx.endPDFPage(); n += 1
        } while start < s.length
        ctx.closePDF()
        return out as Data
    }
}
