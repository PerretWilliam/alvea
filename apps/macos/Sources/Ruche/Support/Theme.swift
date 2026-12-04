import SwiftUI

/// Ruche's honey theme: the accent colour, the brand's gradient and font (SF Rounded heavy: soft, like honey).
extension Color {
    /// Honey amber; deeper in light mode so text and icons in it stay readable.
    static let honey = Color(nsColor: NSColor(name: "honey") { a in
        a.bestMatch(from: [.darkAqua]) == .darkAqua ? NSColor(red: 1.0, green: 0.74, blue: 0.26, alpha: 1) : NSColor(red: 0.86, green: 0.50, blue: 0.04, alpha: 1)
    })
}

extension ShapeStyle where Self == LinearGradient {
    /// The icon's gradient (light honey to orange), for the brand name.
    static var honeyGradient: LinearGradient {
        LinearGradient(colors: [Color(red: 1.0, green: 0.74, blue: 0.20), Color(red: 0.91, green: 0.42, blue: 0.08)], startPoint: .top, endPoint: .bottom)
    }
}

extension Font {
    static func brand(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
}

/// App icon + "Ruche", for the toolbar and the welcome page.
struct BrandMark: View {
    var size: CGFloat = 18
    var body: some View {
        HStack(spacing: size * 0.35) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: size * 1.45, height: size * 1.45)
            Text("Ruche").font(.brand(size)).foregroundStyle(.honeyGradient)
        }
    }
}

/// One look per kind of action, everywhere: the main one honey and filled (on the right), the others plain glass,
/// a destructive one in red with its icon (on the left, away from the main one).
extension View {
    func primaryAction() -> some View { buttonStyle(.glassProminent).tint(.honey) }
    func secondaryAction() -> some View { buttonStyle(.glass).tint(nil) }   // nil: the honey tint would fill the glass
    func destructiveAction() -> some View { buttonStyle(.glass).tint(nil).foregroundStyle(.red) }
}
