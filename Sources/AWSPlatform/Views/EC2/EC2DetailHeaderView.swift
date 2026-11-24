import SwiftUI

struct EC2DetailHeaderView: View {
    @Environment(\.locale) private var locale
    let instance: EC2InstanceModel
    let scope: MonitoringScope?
    let isCurrentSelection: Bool
    let isFavorite: Bool
    let canToggleFavorite: Bool
    let onToggleFavorite: (() -> Void)?
    let onShowRelationships: (() -> Void)?
    let onOpenConsole: (() -> Void)?
    let copyFeedbackDurationNanoseconds: UInt64
    let copyAction: ((String) -> Bool)?
    @StateObject private var copyFeedback = CopyFeedbackState()

    init(
        instance: EC2InstanceModel,
        scope: MonitoringScope?,
        isCurrentSelection: Bool,
        isFavorite: Bool,
        canToggleFavorite: Bool,
        onToggleFavorite: (() -> Void)?,
        onShowRelationships: (() -> Void)?,
        copyFeedbackDurationNanoseconds: UInt64 = CopyFeedbackState.defaultDurationNanoseconds,
        copyAction: ((String) -> Bool)? = nil,
        onOpenConsole: (() -> Void)? = nil
    ) {
        self.instance = instance
        self.scope = scope
        self.isCurrentSelection = isCurrentSelection
        self.isFavorite = isFavorite
        self.canToggleFavorite = canToggleFavorite
        self.onToggleFavorite = onToggleFavorite
        self.onShowRelationships = onShowRelationships
        self.copyFeedbackDurationNanoseconds = copyFeedbackDurationNanoseconds
        self.copyAction = copyAction
        self.onOpenConsole = onOpenConsole
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: WorkspaceLayout.detailActionSpacing) {
                identity.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                actions
            }
            VStack(alignment: .leading, spacing: WorkspaceLayout.detailActionSpacing) {
                identity
                actions.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: WorkspaceLayout.detailTitleSpacing) {
            Text(instance.name).font(.title2.weight(.semibold))
                .textSelection(.enabled).help(instance.name)
                .fixedSize(horizontal: false, vertical: true)
            Text(instance.instanceId).font(.caption.monospaced()).foregroundColor(.secondary)
                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Label(instance.state, systemImage: "circle.fill")
                .font(.caption).foregroundColor(stateColor)
                .symbolRenderingMode(.monochrome)
        }
    }

    private var actions: some View {
        VStack(alignment: .trailing, spacing: WorkspaceLayout.detailActionSpacing) {
            EC2ConnectButton(instance: instance, scope: scope, isCurrentSelection: isCurrentSelection)
            HStack(spacing: WorkspaceLayout.detailActionSpacing) {
                ObservedCopyButton(
                    feedback: copyFeedback,
                    value: instance.instanceId,
                    label: "Copy instance ID",
                    bordered: true,
                    feedbackDurationNanoseconds: copyFeedbackDurationNanoseconds,
                    copyAction: copyAction
                )
                .accessibilityIdentifier("ec2.copyID")
                if let onToggleFavorite {
                    Button(action: onToggleFavorite) { Image(systemName: isFavorite ? "star.fill" : "star") }
                        .disabled(!canToggleFavorite)
                        .help(L10n.text(isFavorite ? "Remove from Favorites" : "Add to Favorites", locale: locale))
                        .accessibilityLabel(L10n.text(isFavorite ? "Remove from Favorites" : "Add to Favorites", locale: locale))
                        .accessibilityIdentifier("ec2.favorite")
                }
                if let onShowRelationships {
                    Button(action: onShowRelationships) { Image(systemName: "point.3.connected.trianglepath.dotted") }
                        .disabled(!isCurrentSelection)
                        .help(L10n.text("View relationships", locale: locale))
                        .accessibilityLabel(L10n.text("View relationships", locale: locale))
                        .accessibilityIdentifier("ec2.relationships")
                }
                if let onOpenConsole {
                    Button(action: onOpenConsole) { Image(systemName: "arrow.up.right.square") }
                        .disabled(!isCurrentSelection)
                        .help(L10n.text("Open in AWS Console", locale: locale))
                        .accessibilityLabel(L10n.text("Open in AWS Console", locale: locale))
                        .accessibilityIdentifier("ec2.openConsole")
                }
            }
        }
        .fixedSize()
    }

    private var stateColor: Color {
        Self.statusColor(for: instance.state)
    }

    static func statusColor(for state: String) -> Color {
        switch state {
        case "running": return .green
        case "pending", "stopping": return .orange
        case "shutting-down", "terminated": return .red
        default: return .secondary
        }
    }
}
