import SwiftUI

/// Desktop context and field layouts defined in DESIGN.md.
enum WorkspaceLayout {
    static let sidebarWidth: CGFloat = 204
    static let sidebarChildIndent: CGFloat = 24
    static let sidebarCaptionSpacing: CGFloat = 3
    static let minimumWindowWidth: CGFloat = 1000
    static let contextSpacing: CGFloat = 12
    static let controlSpacing: CGFloat = 8
    static let sessionMinimum: CGFloat = 140
    static let sessionMaximum: CGFloat = 220
    static let profileMinimum: CGFloat = 190
    static let regionWidth: CGFloat = 260
    static let profilePopoverWidth: CGFloat = 420
    static let profileListHeight: CGFloat = 300
    static let overviewLabelWidth: CGFloat = 132
    static let s3ConfirmationWidth: CGFloat = 520
    static let s3ConfirmationDetailsHeight: CGFloat = 300
    static let contextGroupSpacing: CGFloat = 16
    static let contextGroupTitleSpacing: CGFloat = 6
    static let contextGroupTopPadding: CGFloat = 0
    static let summaryWideMinimum: CGFloat = 680
    static let summarySpacing: CGFloat = 14
    static let summaryPadding: CGFloat = 14
    static let summaryCornerRadius: CGFloat = 7
    static let summaryLabelWidth: CGFloat = 95
    static let summaryFieldSpacing: CGFloat = 10
    static let summaryRowPadding: CGFloat = 6
    static let detailTitleSpacing: CGFloat = 6
    static let detailActionSpacing: CGFloat = 10
    static let listHorizontalPadding: CGFloat = 12
    static let listVerticalPadding: CGFloat = 8
    static let listRowSpacing: CGFloat = 4
    static let quickFilterSpacing: CGFloat = 4
    /// Accent fill for selected sidebar rows and EC2 quick filters.
    static let selectionOpacity: Double = 0.18
    /// Primary fill for hovered sidebar rows and EC2 quick filters; also the Quick Jump entry's resting fill.
    static let hoverOpacity: Double = 0.05
    static let selectionCornerRadius: CGFloat = 6
    static let selectionRowHorizontalPadding: CGFloat = 6
    static let listRowPadding: CGFloat = 8
    static let detailHeaderPadding: CGFloat = 16
    static let detailHeaderSpacing: CGFloat = 8
    /// Shared non-EC2 card surface applied by `.surfaceCard()`.
    static let cardCornerRadius: CGFloat = 8
    static let cardBackgroundOpacity: Double = 0.035
    static let cardBorderOpacity: Double = 0.06
}
