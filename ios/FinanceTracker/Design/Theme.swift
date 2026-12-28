import SwiftUI
import UIKit
import CoreText

/// The "Aura" palette (see /DESIGN.md): a black page, soft colour glowing behind glass, white type.
/// There is one theme; the app is dark whatever the system setting.
enum Aura {
    /// The page.
    static let bg = Color.black
    /// Opaque surfaces: sheets and anything else that floats over content.
    static let card = Color(hex: 0x12151D)
    static let elevated = Color(hex: 0x1C2030)

    /// Glass: white over whatever is behind. `glass` is a card, `glassStrong` a selected or pressed thing.
    static let glass = Color.white.opacity(0.06)
    static let glassStrong = Color.white.opacity(0.14)
    static let border = Color.white.opacity(0.12)
    static let divider = Color.white.opacity(0.07)
    static let grid = Color.white.opacity(0.07)
    static let track = Color.white.opacity(0.08)
    /// Chart series: the other months, and a comparison line.
    static let rest = Color.white.opacity(0.16)
    static let prev = Color.white.opacity(0.45)

    static let text = Color(hex: 0xF4F6FA)
    static let secondary = Color(hex: 0xB9BFCC)
    static let muted = Color(hex: 0x8E96A8)
    static let faint = Color(hex: 0x5C6373)

    /// Controls and the tick on a paid plan.
    static let accent = Color(hex: 0x5DE6B5)
    static let accentStart = Color(hex: 0x19D3B5)
    static let accentEnd = Color(hex: 0x2D5BFF)
    /// The gradient: the add button, Save, the bar or line in question.
    static let gradient = LinearGradient(colors: [accentStart, accentEnd], startPoint: .topLeading, endPoint: .bottomTrailing)

    /// The three lights behind a screen.
    static let glowTeal = Color(hex: 0x10C7AE)
    static let glowBlue = Color(hex: 0x2D5BFF)
    static let glowCoral = Color(hex: 0xFF8A5B)

    /// Money in, good change, "saved".
    static let income = Color(hex: 0x5DE6B5)
    /// Bad change, an average or projection on a chart. `expenseInk` is the same colour as text.
    static let expense = Color(hex: 0xFF8A5B)
    static let expenseInk = Color(hex: 0xFFB08F)
    static let danger = Color(hex: 0xFF5C7A)
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(hex: UInt32) { self.init(UIColor(hex: hex)) }

    /// "#RRGGBB" as stored on a category.
    init(hexString: String) {
        let s = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        self.init(UIColor(hex: UInt32(s, radix: 16) ?? 0x94A3B8))
    }
}

/// One family, Outfit. The big figures are Light, names and headings Medium, everything else Regular.
extension Font {
    static func outfit(_ size: CGFloat) -> Font { .custom("Outfit-Regular", fixedSize: size) }
    static func outfitLight(_ size: CGFloat) -> Font { .custom("Outfit-Light", fixedSize: size) }
    static func outfitMedium(_ size: CGFloat) -> Font { .custom("Outfit-Medium", fixedSize: size) }
    static func outfitSemibold(_ size: CGFloat) -> Font { .custom("Outfit-SemiBold", fixedSize: size) }
}

enum Fonts {
    /// The font files ship in the bundle and are registered at launch, so no Info.plist entry is needed.
    static func register() {
        for name in ["outfit", "outfit_light", "outfit_medium", "outfit_semibold"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
}

enum Metrics {
    /// Side margin for cards.
    static let margin: CGFloat = 16
    /// Space above a section heading.
    static let section: CGFloat = 22
    /// Corner radius of a glass card.
    static let radius: CGFloat = 24
    /// Space under a scrolling screen so its last card clears the floating navigation.
    static let navClearance: CGFloat = 120
}
