import SwiftUI

/// A presentation of already available values. Section actions are the only loading entry points.
struct EC2OverviewSummaryView: View {
    @Environment(\.locale) private var locale
    let instance: EC2InstanceModel
    let detail: EC2InstanceDetailModel?
    let sectionStates: [EC2DetailSection: EC2DetailSectionState]
    let cpuCreditFields: [(String, String)]
    let availableWidth: CGFloat
    let onShowStorage: () -> Void
    let onShowSecurity: () -> Void

    private var wide: Bool { availableWidth >= WorkspaceLayout.summaryWideMinimum }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let column = GridItem(.flexible(), spacing: WorkspaceLayout.summarySpacing, alignment: .topLeading)
            LazyVGrid(columns: Array(repeating: column, count: wide ? 4 : 2), spacing: 20) {
                fact("Instance type", value: instance.instanceType)
                fact("Architecture", value: instance.architecture)
                fact("Private IP", value: instance.privateIP)
                fact("Public IP", value: instance.publicIP)
            }
            .padding(.vertical, 27)
            WorkspaceTheme.border.frame(height: 1)
            sections {
                EC2SummarySection(title: "System configuration", symbol: "cpu") {
                    EC2SummaryFieldRows(items: [
                        ("AMI", instance.imageId ?? "-"),
                        ("Launch Time", format(instance.launchTime)),
                        ("Key Pair", instance.keyName ?? "-")
                    ])
                }
                EC2SummarySection(title: "Network and security", symbol: "network") {
                    EC2SummaryFieldRows(items: [
                        ("VPC", instance.vpcId ?? "-"), ("Subnet", instance.subnetId ?? "-")
                    ])
                    sectionSummary("Security Groups", state: sectionStates[.security],
                                   values: detail?.securityGroups.map { group in
                        [group.name, group.groupId].compactMap { $0 }.joined(separator: " · ")
                    } ?? [], emptyText: "No security group details", actionTitle: "View rules", action: onShowSecurity)
                }
            }
            .padding(.vertical, 24)
            WorkspaceTheme.border.frame(height: 1)
            DisclosureGroup(L10n.text("More configuration", locale: locale)) {
                moreConfiguration
            }
            .padding(.vertical, WorkspaceLayout.summarySpacing)
            .accessibilityIdentifier("ec2.moreConfiguration")
            if !instance.tags.isEmpty {
                WorkspaceTheme.border.frame(height: 1)
                DisclosureGroup {
                    EC2SummaryFieldRows(items: instance.tags.sorted { $0.key < $1.key }.map { ($0.key, $0.value) },
                                        localizesLabels: false)
                } label: {
                    Text("\(L10n.text("Tags", locale: locale)) · \(instance.tags.count)")
                }
                .padding(.vertical, WorkspaceLayout.summarySpacing)
            }
        }
        .foregroundColor(WorkspaceTheme.muted)
    }

    private func fact(_ label: String, value: String?) -> some View {
        VStack(alignment: .leading, spacing: WorkspaceLayout.detailTitleSpacing) {
            Text(L10n.text(label, locale: locale)).font(.callout)
            Text(value ?? "-")
                .font(.system(size: wide ? 20 : 19, weight: .medium))
                .monospacedDigit()
                .foregroundColor(WorkspaceTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .textSelection(.enabled)
                .help(value ?? "-")
        }
    }

    private func sections<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 38))
                          : AnyLayout(VStackLayout(alignment: .leading, spacing: 20))
        return layout { content() }
    }

    private var moreConfiguration: some View {
        VStack(alignment: .leading, spacing: 24) {
            sections {
                EC2SummarySection(title: "CPU and access", symbol: "cpu") {
                    EC2SummaryFieldRows(items: [
                        ("CPU Cores", number(detail?.cpuCoreCount)),
                        ("Threads per Core", number(detail?.threadsPerCore))
                    ] + cpuCreditFields + [
                        ("IAM Profile", detail?.iamProfileARN ?? "-")
                    ])
                }
                EC2SummarySection(title: "Storage", symbol: "externaldrive") {
                    EC2SummaryFieldRows(items: [
                        ("Root Device", detail?.rootDeviceName ?? "-"),
                        ("Root Device Type", detail?.rootDeviceType ?? "-"),
                        ("EBS Optimized", boolean(detail?.ebsOptimized))
                    ])
                    sectionSummary("EBS Volumes", state: sectionStates[.storage],
                                   values: detail?.volumes.map { volume in
                        [volume.volumeId, volume.sizeGiB.map { "\($0) GiB" }, volume.type]
                            .compactMap { $0 }.joined(separator: " · ")
                    } ?? [], emptyText: "No EBS volume details", actionTitle: "View storage", action: onShowStorage)
                }
            }
            EC2SummaryFieldRows(items: [
                ("Instance ID", instance.instanceId), ("State", instance.state),
                ("OS", instance.imageName ?? instance.platformDetails ?? "-"),
                ("Availability Zone", instance.availabilityZone ?? "-"),
                ("Lifecycle", detail?.lifecycle ?? (detail == nil ? "-" : "on-demand")),
                ("IPv6", detail?.ipv6Address ?? "-"),
                ("Private DNS", detail?.privateDNSName ?? "-"),
                ("Public DNS", detail?.publicDNSName ?? "-"),
                ("Source/Destination Check", boolean(detail?.sourceDestCheck)),
                ("Virtualization", detail?.virtualizationType ?? "-"),
                ("Hypervisor", detail?.hypervisor ?? "-"),
                ("Monitoring", detail?.monitoringState ?? "-"),
                ("ENA Support", boolean(detail?.enaSupport)),
                ("Capacity Reservation", detail?.capacityReservationId ?? "-"),
                ("Spot Request", detail?.spotRequestId ?? "-")
            ])
        }
        .padding(.top, WorkspaceLayout.summarySpacing)
    }

    private func sectionSummary(_ title: String, state: EC2DetailSectionState?, values: [String],
                                emptyText: String, actionTitle: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: WorkspaceLayout.detailTitleSpacing) {
            HStack {
                Text(L10n.text(title, locale: locale))
                if state == nil || state == .notLoaded {
                    Text(L10n.text("Not loaded", locale: locale)).font(.caption).foregroundColor(WorkspaceTheme.sub)
                }
                Spacer(minLength: 0)
                Button(L10n.text(actionTitle, locale: locale), action: action)
                    .buttonStyle(.plain)
                    .font(.body)
                    .foregroundColor(WorkspaceTheme.accent)
            }
            switch state ?? .notLoaded {
            case .notLoaded:
                EmptyView()
            case .loading:
                HStack(spacing: WorkspaceLayout.detailTitleSpacing) {
                    ProgressView().controlSize(.small)
                    Text(L10n.text("Loading…", locale: locale)).foregroundColor(.secondary)
                }
            case .failed(let message):
                Label(L10n.text(message, locale: locale), systemImage: "exclamationmark.triangle")
                    .foregroundColor(.secondary)
            case .loaded:
                if values.isEmpty {
                    Text(L10n.text(emptyText, locale: locale)).foregroundColor(.secondary)
                } else {
                    ForEach(values.indices, id: \.self) { index in Text(values[index]) }
                }
            }
        }
        .font(.callout)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, WorkspaceLayout.summaryRowPadding)
        .frame(maxWidth: .infinity, minHeight: 41, alignment: .leading)
        .overlay(alignment: .top) { WorkspaceTheme.line.frame(height: 1) }
    }

    private func boolean(_ value: Bool?) -> String {
        value.map { L10n.text($0 ? "Yes" : "No", locale: locale) } ?? "-"
    }

    private func number(_ value: Int?) -> String { value.map(String.init) ?? "-" }

    private func format(_ date: Date?) -> String {
        date?.formatted(Date.FormatStyle(date: .abbreviated, time: .standard).locale(locale)) ?? "-"
    }
}

private struct EC2SummarySection<Content: View>: View {
    @Environment(\.locale) private var locale
    let title: String
    let symbol: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: WorkspaceLayout.controlSpacing) {
                Image(systemName: symbol).foregroundColor(WorkspaceTheme.muted)
                Text(L10n.text(title, locale: locale)).foregroundColor(WorkspaceTheme.ink)
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.bottom, WorkspaceLayout.contextSpacing)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

private struct EC2SummaryFieldRows: View {
    @Environment(\.locale) private var locale
    let items: [(String, String)]
    var localizesLabels = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: WorkspaceLayout.summaryFieldSpacing) {
                    Text(localizesLabels ? L10n.text(items[index].0, locale: locale) : items[index].0)
                        .font(.callout)
                        .frame(maxWidth: WorkspaceLayout.summaryLabelWidth, alignment: .leading)
                    Text(items[index].1)
                        .font(.body)
                        .monospacedDigit()
                        .foregroundColor(WorkspaceTheme.ink)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, WorkspaceLayout.summaryRowPadding)
                .frame(minHeight: 41)
                if index != items.count - 1 { WorkspaceTheme.line.frame(height: 1) }
            }
        }
    }
}
