@testable import KnowledgeBaseApp
import UIKit
import XCTest

extension PaletteTests {
    func assertToken(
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

    func assertToken(
        _ token: Palette.Token,
        lightRGB: UInt32,
        lightAlpha: CGFloat,
        darkRGB: UInt32,
        darkAlpha: CGFloat,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        assertRGBA(
            token.resolved(for: .light),
            rgb: lightRGB,
            alpha: lightAlpha,
            label: "light",
            file: file,
            line: line
        )
        assertRGBA(
            token.resolved(for: .dark),
            rgb: darkRGB,
            alpha: darkAlpha,
            label: "dark",
            file: file,
            line: line
        )
        assertRGBA(
            token.lightValue,
            rgb: lightRGB,
            alpha: lightAlpha,
            label: "lightValue",
            file: file,
            line: line
        )
        assertRGBA(
            token.darkValue,
            rgb: darkRGB,
            alpha: darkAlpha,
            label: "darkValue",
            file: file,
            line: line
        )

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

    func assertRGBA(
        _ color: UIColor,
        rgb: UInt32,
        alpha: CGFloat,
        label: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alphaOut: CGFloat = 0
        XCTAssertTrue(
            color.getRed(
                &red,
                green: &green,
                blue: &blue,
                alpha: &alphaOut
            ),
            "\(label): getRed failed",
            file: file,
            line: line
        )

        let expectedRed = CGFloat((rgb >> 16) & 0xFF) / 255
        let expectedGreen = CGFloat((rgb >> 8) & 0xFF) / 255
        let expectedBlue = CGFloat(rgb & 0xFF) / 255

        XCTAssertEqual(
            red,
            expectedRed,
            accuracy: 0.001,
            "\(label) red",
            file: file,
            line: line
        )
        XCTAssertEqual(
            green,
            expectedGreen,
            accuracy: 0.001,
            "\(label) green",
            file: file,
            line: line
        )
        XCTAssertEqual(
            blue,
            expectedBlue,
            accuracy: 0.001,
            "\(label) blue",
            file: file,
            line: line
        )
        XCTAssertEqual(
            alphaOut,
            alpha,
            accuracy: 0.001,
            "\(label) alpha",
            file: file,
            line: line
        )
    }
}
