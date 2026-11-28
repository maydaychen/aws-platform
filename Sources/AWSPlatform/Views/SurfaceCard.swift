import AppKit
import SwiftUI

/// Semantic fills for the shared non-EC2 card surface defined in DESIGN.md.
enum SurfaceCardFill {
    /// A light `primary` tint over the window surface.
    case subtle
    /// The system control background, for field grids, field rows and panels.
    case control
}

/// Applies the shared non-EC2 card surface: semantic fill, 8 pt corner radius and a 1 pt light border.
/// Padding stays with each card's content so existing layouts keep their spacing.
/// EC2 summary cards and SNS relationship nodes keep their own styles.
struct SurfaceCardModifier: ViewModifier {
    let fill: SurfaceCardFill
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: WorkspaceLayout.cardCornerRadius)
        content
            .background(fillColor, in: shape)
            .overlay(
                shape.strokeBorder(
                    contrast == .increased ? Color.primary : Color.primary.opacity(WorkspaceLayout.cardBorderOpacity),
                    lineWidth: 1
                )
            )
    }

    private var fillColor: Color {
        switch fill {
        case .subtle: return Color.primary.opacity(WorkspaceLayout.cardBackgroundOpacity)
        case .control: return Color(nsColor: .controlBackgroundColor)
        }
    }
}

extension View {
    func surfaceCard(_ fill: SurfaceCardFill = .subtle) -> some View {
        modifier(SurfaceCardModifier(fill: fill))
    }
}
