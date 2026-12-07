@testable import KnowledgeBaseApp
import UIKit
import XCTest

final class PaletteTests: XCTestCase {
    func testBackgroundTokens() {
        assertToken(
            Palette.Background.page,
            light: 0xF2F2F7,
            dark: 0x000000
        )
        assertToken(
            Palette.Background.surface,
            light: 0xFFFFFF,
            dark: 0x1C1C1E
        )
        assertToken(
            Palette.Background.elevated,
            light: 0xFFFFFF,
            dark: 0x2C2C2E
        )
        assertToken(
            Palette.Background.overlay,
            lightRGB: 0x000000,
            lightAlpha: 0.40,
            darkRGB: 0x000000,
            darkAlpha: 0.45
        )
    }

    func testTextTokens() {
        assertToken(
            Palette.Text.primary,
            light: 0x1C1C1E,
            dark: 0xF2F2F7
        )
        assertToken(
            Palette.Text.secondary,
            light: 0x8E8E93,
            dark: 0x8E8E93
        )
        assertToken(
            Palette.Text.hint,
            light: 0x636366,
            dark: 0x636366
        )
        assertToken(
            Palette.Text.link,
            light: 0x007AFF,
            dark: 0x0A84FF
        )
        assertToken(
            Palette.Text.contrast,
            light: 0xFFFFFF,
            dark: 0xFFFFFF
        )
    }

    func testIconTokens() {
        assertToken(
            Palette.Icon.primary,
            light: 0x1C1C1E,
            dark: 0xF2F2F7
        )
        assertToken(
            Palette.Icon.accent,
            light: 0x007AFF,
            dark: 0x0A84FF
        )
        assertToken(
            Palette.Icon.danger,
            light: 0xFF3B30,
            dark: 0xFF453A
        )
    }

    func testUITokens() {
        assertToken(
            Palette.UI.accent,
            light: 0x007AFF,
            dark: 0x0A84FF
        )
        assertToken(
            Palette.UI.onAccent,
            light: 0xFFFFFF,
            dark: 0xFFFFFF
        )
        assertToken(
            Palette.UI.danger,
            light: 0xFF3B30,
            dark: 0xFF453A
        )
        assertToken(
            Palette.UI.success,
            light: 0x34C759,
            dark: 0x30D158
        )
        assertToken(
            Palette.UI.warning,
            light: 0xFF9500,
            dark: 0xFF9F0A
        )
        assertToken(
            Palette.UI.divider,
            light: 0xD1D1D6,
            dark: 0x38383A
        )
        assertToken(
            Palette.UI.inactive,
            light: 0xC7C7CC,
            dark: 0x636366
        )
    }

    func testExternalTokens() {
        assertToken(
            Palette.External.telegram,
            light: 0x2AABEE,
            dark: 0x2AABEE
        )
    }

    func testDynamicUIColorFollowsTraitCollection() {
        let token = Palette.UI.accent
        let lightTraits = UITraitCollection(userInterfaceStyle: .light)
        let darkTraits = UITraitCollection(userInterfaceStyle: .dark)

        assertRGBA(
            token.value.resolvedColor(with: lightTraits),
            rgb: 0x007AFF,
            alpha: 1,
            label: "accent light via value"
        )
        assertRGBA(
            token.value.resolvedColor(with: darkTraits),
            rgb: 0x0A84FF,
            alpha: 1,
            label: "accent dark via value"
        )
    }
}
