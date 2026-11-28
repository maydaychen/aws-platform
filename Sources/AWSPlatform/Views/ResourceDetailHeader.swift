import SwiftUI

/// Shared title bar for non-EC2 detail views: a selectable `.title2` semibold title with trailing
/// actions, followed by subtitle, read-only notes, identifiers or plain status text.
/// It adds no status colors or badges; EC2 keeps `EC2DetailHeaderView` for its Connect action.
struct ResourceDetailHeader<Actions: View, Details: View>: View {
    let title: String
    var titleLineLimit: Int?
    private let actions: Actions
    private let details: Details

    init(_ title: String, titleLineLimit: Int? = nil,
         @ViewBuilder actions: () -> Actions, @ViewBuilder details: () -> Details) {
        self.title = title
        self.titleLineLimit = titleLineLimit
        self.actions = actions()
        self.details = details()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WorkspaceLayout.detailHeaderSpacing) {
            HStack(alignment: .top, spacing: WorkspaceLayout.detailActionSpacing) {
                Text(title)
                    .font(.title2.weight(.semibold))
                    .lineLimit(titleLineLimit)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(title)
                Spacer(minLength: 0)
                actions
            }
            details
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(WorkspaceLayout.detailHeaderPadding)
    }
}
