import SwiftUI
import UIKit
import CoreText

/// The "Statement" palette (see /DESIGN.md). Dark mode is the same design printed light-on-dark.
enum Ink {
    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
    static let bg = dyn(0xF3EEE3, 0x161412)
    static let card = dyn(0xF8F4EB, 0x1E1B18)
    static let hover = dyn(0xDDD5C4, 0x37322C)
    /// Rules, bars, the selected tab, buttons, and the main text colour.
    static let ink = dyn(0x1A1814, 0xEFE8D8)
    static let onInk = dyn(0xF3EEE3, 0x161412)
    static let income = dyn(0x1F6B45, 0x7FCB9F)
    static let expense = dyn(0xB8331A, 0xF0755C)
    static let secondary = dyn(0x4A453C, 0xBDB5A5)
    static let muted = dyn(0x676053, 0x958D7F)
    static let faint = dyn(0xB9B1A2, 0x4D473F)
    static let dotted = ink.opacity(0.36)
    static let grid = ink.opacity(0.14)
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    /// "#RRGGBB" as stored on a category.
    init(hexString: String) {
        let s = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        self.init(UIColor(hex: UInt32(s, radix: 16) ?? 0x94A3B8))
    }
}

/// Two faces: Instrument Serif for words and the big figures, IBM Plex Mono for every other figure and label.
extension Font {
    static func serif(_ size: CGFloat) -> Font { .custom("InstrumentSerif-Regular", fixedSize: size) }
    static func serifItalic(_ size: CGFloat) -> Font { .custom("InstrumentSerif-Italic", fixedSize: size) }
    static func mono(_ size: CGFloat) -> Font { .custom("IBMPlexMono-Regular", fixedSize: size) }
    static func monoMedium(_ size: CGFloat) -> Font { .custom("IBMPlexMono-Medium", fixedSize: size) }
    static func monoSemibold(_ size: CGFloat) -> Font { .custom("IBMPlexMono-SemiBold", fixedSize: size) }
}

enum Fonts {
    /// The font files ship in the bundle and are registered at launch, so no Info.plist entry is needed.
    static func register() {
        for name in ["serif", "serif_italic", "mono", "mono_medium", "mono_semibold"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
}

enum Metrics {
    static let margin: CGFloat = 22
    static let section: CGFloat = 34
}
