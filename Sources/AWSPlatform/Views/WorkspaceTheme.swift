import SwiftUI

enum WorkspaceTheme {
    static let paper = color(0x0c111b, 0xfdfdfe)
    static let bar = color(0x101621, 0xfbfbfc)
    static let nav = color(0x101622, 0xf0f2f5)
    static let glass = color(0x131d2a, 0xffffff)
    static let surface = color(0x121b28, 0xffffff)
    static let border = color(0xffffff, 0x192638, alpha: (0x17, 0x20))
    static let line = color(0xe1efff, 0x26324a, alpha: (0x15, 0x17))
    static let ink = color(0xf2f6fc, 0x171b21)
    static let muted = color(0x9caec4, 0x515c6c)
    static let sub = color(0x8092aa, 0x626d7d)
    static let accent = color(0x82c8ff, 0x144ca4)
    static let press = color(0xc0e6ff, 0x1b212a)
    static let onPress = color(0x071d30, 0xffffff)
    static let success = color(0x63e1b1, 0x087b54)
    static let active = color(0x182b42, 0xe1ebf9)
    static let ring = color(0x65adff, 0xcedef4, alpha: (0x41, 0xff))
    static let star = color(0xffce7d, 0x9a6703)
    static let selectionGradient = LinearGradient(
        colors: [color(0x1c3551, 0xe1ebf9), color(0x16263b, 0xe1ebf9)],
        startPoint: .leading, endPoint: .trailing
    )

    private static func color(_ dark: UInt32, _ light: UInt32, alpha: (UInt8, UInt8) = (255, 255)) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = isDark ? dark : light
            return NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255,
                           alpha: CGFloat(isDark ? alpha.0 : alpha.1) / 255)
        })
    }
}

private struct WorkspaceIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: WorkspaceLayout.actionRadius, style: .continuous)
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .frame(width: WorkspaceLayout.actionSize, height: WorkspaceLayout.actionSize)
            .foregroundStyle(hovered ? WorkspaceTheme.accent : WorkspaceTheme.muted)
            .background(configuration.isPressed ? WorkspaceTheme.active : WorkspaceTheme.surface, in: shape)
            .overlay(shape.strokeBorder(hovered ? WorkspaceTheme.ring : WorkspaceTheme.border))
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.45)
            .onHover { hovered = $0 }
    }
}

extension View {
    func workspaceIconButton() -> some View {
        buttonStyle(WorkspaceIconButtonStyle())
    }
}
