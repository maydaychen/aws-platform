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
        VStack(alignment: .leading, spacing: WorkspaceLayout.detailActionSpacing) {
            status
            ViewThatFits(in: .horizontal) {
                VStack(alignment: .leading, spacing: WorkspaceLayout.detailActionSpacing) {
                    HStack(spacing: WorkspaceLayout.contextGroupSpacing) {
                        title.font(.system(size: 36, weight: .semibold))
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 0)
                        actions
                    }
                    identifier
                }
                VStack(alignment: .leading, spacing: WorkspaceLayout.detailActionSpacing) {
                    title.font(.title.weight(.semibold))
                    identifier
                    actions.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var status: some View {
        let color = Self.statusColor(for: instance.state)
        return HStack(spacing: WorkspaceLayout.detailActionSpacing) {
            Circle().fill(color).frame(width: 7, height: 7)
                .background(Circle().fill(color.opacity(0.1)).padding(-4))
                .accessibilityHidden(true)
            Text(Self.stateTitle(for: instance.state, locale: locale))
                .foregroundColor(instance.state == "running" ? color : WorkspaceTheme.muted)
                .fontWeight(.medium)
            if let zone = instance.availabilityZone, !zone.isEmpty {
                Text("·").accessibilityHidden(true)
                Text(zone).textSelection(.enabled)
            }
        }
        .font(.body)
        .foregroundColor(WorkspaceTheme.muted)
    }

    private var title: some View {
        Text(instance.name)
            .foregroundColor(WorkspaceTheme.ink)
            .textSelection(.enabled)
            .help(instance.name)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var identifier: some View {
        HStack(spacing: WorkspaceLayout.detailTitleSpacing) {
            Text(instance.instanceId).font(.body.monospaced())
                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            ObservedCopyButton(
                feedback: copyFeedback, value: instance.instanceId, label: "Copy instance ID", bordered: true,
                feedbackDurationNanoseconds: copyFeedbackDurationNanoseconds, copyAction: copyAction
            )
            .buttonStyle(.plain)
            .accessibilityIdentifier("ec2.copyID")
        }
        .foregroundColor(WorkspaceTheme.muted)
    }

    private var actions: some View {
        HStack(spacing: WorkspaceLayout.detailActionSpacing) {
            EC2ConnectButton(instance: instance, scope: scope, isCurrentSelection: isCurrentSelection)
            if let onToggleFavorite {
                let label = L10n.text(isFavorite ? "Remove from Favorites" : "Add to Favorites", locale: locale)
                Button(action: onToggleFavorite) {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundColor(isFavorite ? WorkspaceTheme.star : WorkspaceTheme.ink)
                }
                .workspaceIconButton()
                .disabled(!canToggleFavorite)
                .help(label)
                .accessibilityLabel(label)
                .accessibilityIdentifier("ec2.favorite")
            }
            if let onShowRelationships {
                Button(action: onShowRelationships) { Image(systemName: "point.3.connected.trianglepath.dotted") }
                    .workspaceIconButton()
                    .disabled(!isCurrentSelection)
                    .help(L10n.text("View relationships", locale: locale))
                    .accessibilityLabel(L10n.text("View relationships", locale: locale))
                    .accessibilityIdentifier("ec2.relationships")
            }
            if let onOpenConsole {
                Button(action: onOpenConsole) { Image(systemName: "arrow.up.right.square") }
                    .workspaceIconButton()
                    .disabled(!isCurrentSelection)
                    .help(L10n.text("Open in AWS Console", locale: locale))
                    .accessibilityLabel(L10n.text("Open in AWS Console", locale: locale))
                    .accessibilityIdentifier("ec2.openConsole")
            }
        }
        .fixedSize()
    }

    static func stateTitle(for state: String, locale: Locale) -> String {
        switch state {
        case "running": return L10n.text("Running", locale: locale)
        case "stopped": return L10n.text("Stopped", locale: locale)
        case "pending": return L10n.text("Pending", locale: locale)
        case "stopping": return L10n.text("Stopping", locale: locale)
        case "shutting-down": return L10n.text("Shutting down", locale: locale)
        case "terminated": return L10n.text("Terminated", locale: locale)
        default: return state
        }
    }

    static func statusColor(for state: String) -> Color {
        switch state {
        case "running": return WorkspaceTheme.success
        case "pending", "stopping": return .orange
        case "shutting-down", "terminated": return .red
        default: return WorkspaceTheme.sub
        }
    }
}
