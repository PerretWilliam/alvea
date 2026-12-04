import SwiftUI
import CoreText

/// Ruche's own fonts (variable, bundled in Resources/Fonts). Sans for the UI, Mono for code, Display only for the brand
/// and titles of 24pt and more (its counters close up below that).
extension Font {
    static func mono(_ size: CGFloat, _ weight: Weight = .regular) -> Font { .custom("Ruche Mono", size: size).weight(weight) }
    static func sans(_ size: CGFloat, _ weight: Weight = .regular) -> Font { .custom("Ruche Sans", size: size).weight(weight) }
    static func display(_ size: CGFloat, _ weight: Weight = .bold) -> Font {
        size >= 24 ? .custom("Ruche Display", size: size).weight(weight) : sans(size, .bold)
    }
}

enum Fonts {
    /// Registers the bundled fonts for this process; the Info.plist key (ATSApplicationFontsPath) only covers the built .app, not `swift run`.
    static func register() {
        let dirs = [Bundle.main.resourceURL?.appendingPathComponent("Fonts"), URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../Fonts")]
        for case let dir? in dirs {
            guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil), !files.isEmpty else { continue }
            for f in files where f.pathExtension == "ttf" { CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil) }
            return
        }
    }
}
