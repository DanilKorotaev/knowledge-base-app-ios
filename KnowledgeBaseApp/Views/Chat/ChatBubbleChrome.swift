import SwiftUI
import UIKit

/// Colors for message chrome. Outgoing sits on `Palette.UI.accent`.
enum ChatBubbleChrome {
    case outgoing
    case incoming

    var primaryText: Color {
        switch self {
        case .outgoing: Palette.Text.contrast.color
        case .incoming: Palette.Text.primary.color
        }
    }

    var secondaryText: Color {
        switch self {
        case .outgoing: Palette.Text.contrast.color.opacity(0.78)
        case .incoming: Palette.Text.secondary.color
        }
    }

    var icon: Color { primaryText }

    var controlFill: Color {
        switch self {
        case .outgoing: Palette.Text.contrast.color
        case .incoming: Palette.UI.accent.color
        }
    }

    var chipBackground: Color {
        switch self {
        case .outgoing: Palette.Text.contrast.color.opacity(0.16)
        case .incoming: Palette.Background.elevated.color
        }
    }

    var codeBackground: Color {
        switch self {
        case .outgoing: Palette.Text.contrast.color.opacity(0.18)
        case .incoming: Palette.Background.elevated.color
        }
    }

    var quoteBar: Color {
        switch self {
        case .outgoing: Palette.Text.contrast.color.opacity(0.7)
        case .incoming: Palette.UI.accent.color
        }
    }

    var divider: Color {
        switch self {
        case .outgoing: Palette.Text.contrast.color.opacity(0.28)
        case .incoming: Palette.UI.divider.color
        }
    }

    /// Markdown / HTML attributed runs often bake their own colors; force readable ones.
    func recolor(_ attributed: AttributedString) -> AttributedString {
        var copy = attributed
        for run in copy.runs {
            copy[run.range].foregroundColor = uiPrimary
            if run.link != nil {
                copy[run.range].underlineStyle = .single
            }
        }
        return copy
    }

    private var uiPrimary: UIColor {
        switch self {
        case .outgoing: Palette.Text.contrast.uiColor
        case .incoming: Palette.Text.primary.uiColor
        }
    }
}
