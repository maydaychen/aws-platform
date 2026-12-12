import SwiftUI

struct EC2SecurityRulesView: View {
    @Environment(\.locale) private var locale
    let groups: [EC2SecurityGroupModel]
    private let summary: EC2SecurityRuleSummary

    private enum Layout {
        static let protocolWidth: CGFloat = 80
        static let portWidth: CGFloat = 96
        static let targetWidth: CGFloat = 220
        static let groupWidth: CGFloat = 220
        static let descriptionWidth: CGFloat = 240
        static let columnSpacing: CGFloat = 12
        static let rowSpacing: CGFloat = 8
        static let sectionSpacing: CGFloat = 24
        static let lineSpacing: CGFloat = 6
        static let inlineSpacing: CGFloat = 10
        static let rowPadding: CGFloat = 13
        static let heading = Font.system(size: 15, weight: .semibold)
        static let emphasis = Font.system(size: 14, weight: .medium)
        static let secondary = Font.system(size: 12)
    }

    init(groups: [EC2SecurityGroupModel]) {
        self.groups = groups
        summary = EC2SecurityRuleSummary(groups: groups)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.sectionSpacing) {
            ruleSection("Inbound rules", rows: summary.inbound, inbound: true)
            ruleSection("Outbound rules", rows: summary.outbound, inbound: false)
            if groups.isEmpty {
                Text(L10n.text("No security group rule details", locale: locale))
                    .font(.caption)
                    .foregroundColor(WorkspaceTheme.muted)
            } else {
                DisclosureGroup {
                    groupMetadata
                } label: {
                    HStack(spacing: Layout.rowSpacing) {
                        Text(L10n.text("Security group details", locale: locale))
                            .font(.headline)
                        Text(L10n.format(groups.count == 1 ? "%@ security group" : "%@ security groups",
                                         String(groups.count), locale: locale))
                            .font(Layout.secondary)
                            .foregroundColor(WorkspaceTheme.muted)
                    }
                }
            }
        }
        .foregroundColor(WorkspaceTheme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var groupMetadata: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(groups) { group in
                GroupBox {
                    DetailGrid(items: [
                        ("Group ID", group.groupId),
                        ("Name", group.name ?? "-"),
                        ("VPC", group.vpcId ?? "-"),
                        ("Description", group.description ?? "-")
                    ])
                } label: {
                    HStack(alignment: .top, spacing: Layout.rowSpacing) {
                        Text(verbatim: group.name ?? group.groupId)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        CopyButton(value: group.groupId, label: "Copy security group ID")
                    }
                }
            }
        }
        .padding(.top, Layout.columnSpacing)
    }

    private func ruleSection(_ title: String, rows: [EC2SecurityRuleSummaryRow], inbound: Bool) -> some View {
        VStack(alignment: .leading, spacing: Layout.columnSpacing) {
            HStack(spacing: Layout.rowSpacing) {
                Image(systemName: inbound ? "arrow.down.left" : "arrow.up.right")
                    .foregroundColor(WorkspaceTheme.muted)
                    .accessibilityHidden(true)
                Text(L10n.text(title, locale: locale))
                    .font(Layout.heading)
                Spacer(minLength: 0)
                Text(L10n.format(rows.count == 1 ? "%@ rule" : "%@ rules", String(rows.count), locale: locale))
                    .font(Layout.secondary)
                    .foregroundColor(WorkspaceTheme.muted)
            }
            if rows.isEmpty {
                Text(L10n.text(inbound ? "No inbound rules returned." : "No outbound rules returned.", locale: locale))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ViewThatFits(in: .horizontal) {
                    VStack(alignment: .leading, spacing: 0) {
                        tableHeader(inbound: inbound)
                        Divider()
                        ForEach(rows) { row in
                            tableRow(row)
                            Divider()
                        }
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(rows) { row in
                            WorkspaceTheme.line.frame(height: 1)
                            stackedRow(row, inbound: inbound)
                        }
                    }
                }
            }
        }
    }

    private func stackedRow(_ row: EC2SecurityRuleSummaryRow, inbound: Bool) -> some View {
        let rule = row.rule
        let ports = rule.portRange == "All" ? L10n.text("All", locale: locale) : rule.portRange
        let traffic = rule.protocolName == "All" && rule.portRange == "All"
            ? L10n.text("All protocols", locale: locale)
            : "\(rule.protocolName) \(ports)"
        return VStack(alignment: .leading, spacing: Layout.lineSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: Layout.inlineSpacing) {
                Text(verbatim: traffic)
                    .font(Layout.emphasis)
                    .frame(width: Layout.portWidth, alignment: .leading)
                Text(L10n.text(inbound ? "Source" : "Destination", locale: locale))
                    .foregroundColor(WorkspaceTheme.muted)
                    .fixedSize()
                Text(verbatim: rule.source)
                    .font(Layout.secondary.monospaced())
            }
            let owner = HStack(alignment: .firstTextBaseline, spacing: Layout.inlineSpacing) {
                Text(L10n.text("Security group", locale: locale))
                    .foregroundColor(WorkspaceTheme.muted)
                    .fixedSize()
                if let name = row.groupName {
                    Text(verbatim: name).font(Layout.emphasis)
                }
                Text(verbatim: row.groupId)
                    .font(Layout.secondary.monospaced())
                    .foregroundColor(WorkspaceTheme.muted)
                    .layoutPriority(1)
            }
            if let note = rule.description, !note.isEmpty {
                let description = Text(verbatim: note).foregroundColor(WorkspaceTheme.muted)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Layout.inlineSpacing) {
                        owner
                        Spacer(minLength: 0)
                        description
                    }
                    VStack(alignment: .leading, spacing: Layout.lineSpacing) {
                        owner
                        description
                    }
                }
            } else {
                owner
            }
        }
        .font(Layout.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .padding(.vertical, Layout.rowPadding)
    }

    private func tableHeader(inbound: Bool) -> some View {
        HStack(alignment: .top, spacing: Layout.columnSpacing) {
            headerCell("Protocol", width: Layout.protocolWidth)
            headerCell("Ports / ICMP type and code", width: Layout.portWidth)
            headerCell(inbound ? "Source" : "Destination", width: Layout.targetWidth)
            headerCell("Security group", width: Layout.groupWidth)
            headerCell("Description", width: Layout.descriptionWidth)
        }
        .padding(.vertical, Layout.rowSpacing)
    }

    private func tableRow(_ row: EC2SecurityRuleSummaryRow) -> some View {
        HStack(alignment: .top, spacing: Layout.columnSpacing) {
            valueCell(row.rule.protocolName, width: Layout.protocolWidth)
            valueCell(row.rule.portRange, width: Layout.portWidth)
            valueCell(row.rule.source, width: Layout.targetWidth)
            VStack(alignment: .leading, spacing: Layout.rowSpacing) {
                Text(verbatim: row.groupName ?? "-")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: row.groupId)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: Layout.groupWidth, alignment: .leading)
            .textSelection(.enabled)
            valueCell(row.rule.description.flatMap { $0.isEmpty ? nil : $0 } ?? "-", width: Layout.descriptionWidth)
        }
        .padding(.vertical, Layout.rowSpacing)
    }

    private func headerCell(_ title: String, width: CGFloat) -> some View {
        Text(L10n.text(title, locale: locale))
            .font(.caption)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: width, alignment: .leading)
    }

    private func valueCell(_ value: String, width: CGFloat) -> some View {
        Text(verbatim: value)
            .font(.callout)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: width, alignment: .leading)
    }
}
