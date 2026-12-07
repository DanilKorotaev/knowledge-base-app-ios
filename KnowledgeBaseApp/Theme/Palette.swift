import SwiftUI
import UIKit

/// Semantic colors from Figma collections **KB / Light** and **KB / Dark**.
/// One token holds both appearances; the system picks via `traitCollection`.
enum Palette {
    /// Adaptive token (not named `Color` to avoid clashing with SwiftUI).
    struct Token: Equatable {
        let lightValue: UIColor
        let darkValue: UIColor

        /// Dynamic `UIColor` that resolves for the current interface style.
        var value: UIColor {
            UIColor { traits in
                traits.userInterfaceStyle == .dark ? darkValue : lightValue
            }
        }

        var uiColor: UIColor { value }

        var color: SwiftUI.Color { SwiftUI.Color(value) }

        /// Resolves a concrete color for an explicit style (tests / previews).
        func resolved(for style: UIUserInterfaceStyle) -> UIColor {
            style == .dark ? darkValue : lightValue
        }
    }

    enum Background {
        static let page = Token(light: 0xF2F2F7, dark: 0x000000)
        static let surface = Token(light: 0xFFFFFF, dark: 0x1C1C1E)
        static let elevated = Token(light: 0xFFFFFF, dark: 0x2C2C2E)
        static let overlay = Token(
            light: UIColor(rgb: 0x000000, alpha: 0.40),
            dark: UIColor(rgb: 0x000000, alpha: 0.45)
        )
    }

    enum Text {
        static let primary = Token(light: 0x1C1C1E, dark: 0xF2F2F7)
        static let secondary = Token(light: 0x8E8E93, dark: 0x8E8E93)
        static let hint = Token(light: 0x636366, dark: 0x636366)
        static let link = Token(light: 0x007AFF, dark: 0x0A84FF)
        static let contrast = Token(light: 0xFFFFFF, dark: 0xFFFFFF)
    }

    enum Icon {
        static let primary = Token(light: 0x1C1C1E, dark: 0xF2F2F7)
        static let accent = Token(light: 0x007AFF, dark: 0x0A84FF)
        static let danger = Token(light: 0xFF3B30, dark: 0xFF453A)
    }

    enum UI {
        static let accent = Token(light: 0x007AFF, dark: 0x0A84FF)
        static let onAccent = Token(light: 0xFFFFFF, dark: 0xFFFFFF)
        static let danger = Token(light: 0xFF3B30, dark: 0xFF453A)
        static let success = Token(light: 0x34C759, dark: 0x30D158)
        static let warning = Token(light: 0xFF9500, dark: 0xFF9F0A)
        static let divider = Token(light: 0xD1D1D6, dark: 0x38383A)
        static let inactive = Token(light: 0xC7C7CC, dark: 0x636366)
    }

    enum External {
        static let telegram = Token(light: 0x2AABEE, dark: 0x2AABEE)
    }
}

private extension Palette.Token {
    init(light: UInt32, dark: UInt32) {
        self.init(light: UIColor(rgb: light), dark: UIColor(rgb: dark))
    }

    init(light: UIColor, dark: UIColor) {
        self.lightValue = light
        self.darkValue = dark
    }
}

private extension UIColor {
    convenience init(rgb: UInt32, alpha: CGFloat = 1) {
        let red = CGFloat((rgb >> 16) & 0xFF) / 255
        let green = CGFloat((rgb >> 8) & 0xFF) / 255
        let blue = CGFloat(rgb & 0xFF) / 255
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}
