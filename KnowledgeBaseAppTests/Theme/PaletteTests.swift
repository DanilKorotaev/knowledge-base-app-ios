@testable import KnowledgeBaseApp
import UIKit
import XCTest

final class PaletteTests: XCTestCase {
    func testBackgroundTokens() {
        assertToken(Palette.Background.page, light: 0xF2F2F7, dark: 0x000000)
        assertToken(Palette.Background.surface, light: 0xFFFFFF, dark: 0x1C1C1E)
        assertToken(Palette.Background.elevated, light: 0xFFFFFF, dark: 0x2C2C2E)
        assertToken(
            Palette.Background.overlay,
            lightRGB: 0x000000,
            lightAlpha: 0.40,
            darkRGB: 0x000000,
            darkAlpha: 0.45
        )
    }

    func testTextTokens() {
        assertToken(Palette.Text.primary, light: 0x1C1C1E, dark: 0xF2F2F7)
        assertToken(Palette.Text.secondary, light: 0x8E8E93, dark: 0x8E8E93)
        assertToken(Palette.Text.hint, light: 0x636366, dark: 0x636366)
        assertToken(Palette.Text.link, light: 0x007AFF, dark: 0x0A84FF)
        assertToken(Palette.Text.contrast, light: 0xFFFFFF, dark: 0xFFFFFF)
    }

    func testIconTokens() {
        assertToken(Palette.Icon.primary, light: 0x1C1C1E, dark: 0xF2F2F7)
        assertToken(Palette.Icon.accent, light: 0x007AFF, dark: 0x0A84FF)
        assertToken(Palette.Icon.danger, light: 0xFF3B30, dark: 0xFF453A)
    }

    func testUITokens() {
        assertToken(Palette.UI.accent, light: 0x007AFF, dark: 0x0A84FF)
        assertToken(Palette.UI.onAccent, light: 0xFFFFFF, dark: 0xFFFFFF)
        assertToken(Palette.UI.danger, light: 0xFF3B30, dark: 0xFF453A)
        assertToken(Palette.UI.success, light: 0x34C759, dark: 0x30D158)
        assertToken(Palette.UI.warning, light: 0xFF9500, dark: 0xFF9F0A)
        assertToken(Palette.UI.divider, light: 0xD1D1D6, dark: 0x38383A)
        assertToken(Palette.UI.inactive, light: 0xC7C7CC, dark: 0x636366)
    }

    func testExternalTokens() {
        assertToken(Palette.External.telegram, light: 0x2AABEE, dark: 0x2AABEE)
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

    // MARK: - Helpers

    private func assertToken(
        _ token: Palette.Token,
        light: UInt32,
        dark: UInt32,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        assertToken(
            token,
            lightRGB: light,
            lightAlpha: 1,
            darkRGB: dark,
            darkAlpha: 1,
            file: file,
            line: line
        )
    }

    private func assertToken(
        _ token: Palette.Token,
        lightRGB: UInt32,
        lightAlpha: CGFloat,
        darkRGB: UInt32,
        darkAlpha: CGFloat,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        assertRGBA(token.resolved(for: .light), rgb: lightRGB, alpha: lightAlpha, label: "light", file: file, line: line)
        assertRGBA(token.resolved(for: .dark), rgb: darkRGB, alpha: darkAlpha, label: "dark", file: file, line: line)
        assertRGBA(token.lightValue, rgb: lightRGB, alpha: lightAlpha, label: "lightValue", file: file, line: line)
        assertRGBA(token.darkValue, rgb: darkRGB, alpha: darkAlpha, label: "darkValue", file: file, line: line)

        let lightTraits = UITraitCollection(userInterfaceStyle: .light)
        let darkTraits = UITraitCollection(userInterfaceStyle: .dark)
        assertRGBA(
            token.uiColor.resolvedColor(with: lightTraits),
            rgb: lightRGB,
            alpha: lightAlpha,
            label: "uiColor light",
            file: file,
            line: line
        )
        assertRGBA(
            token.uiColor.resolvedColor(with: darkTraits),
            rgb: darkRGB,
            alpha: darkAlpha,
            label: "uiColor dark",
            file: file,
            line: line
        )
    }

    private func assertRGBA(
        _ color: UIColor,
        rgb: UInt32,
        alpha: CGFloat,
        label: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        XCTAssertTrue(
            color.getRed(&r, green: &g, blue: &b, alpha: &a),
            "\(label): getRed failed",
            file: file,
            line: line
        )

        let expectedR = CGFloat((rgb >> 16) & 0xFF) / 255
        let expectedG = CGFloat((rgb >> 8) & 0xFF) / 255
        let expectedB = CGFloat(rgb & 0xFF) / 255

        XCTAssertEqual(r, expectedR, accuracy: 0.001, "\(label) red", file: file, line: line)
        XCTAssertEqual(g, expectedG, accuracy: 0.001, "\(label) green", file: file, line: line)
        XCTAssertEqual(b, expectedB, accuracy: 0.001, "\(label) blue", file: file, line: line)
        XCTAssertEqual(a, alpha, accuracy: 0.001, "\(label) alpha", file: file, line: line)
    }
}
