import SwiftUI

struct WorkspaceBrowser<ResourceList: View, Detail: View>: View {
    @Binding var selectedService: AWSService
    @Binding var destination: WorkspaceDestination
    let ec2: EC2ViewModel
    var isNavigating: Bool
    @ViewBuilder var resourceList: () -> ResourceList
    @ViewBuilder var detail: () -> Detail

    var body: some View {
        let showsInstances = destination == .resources && selectedService == .ec2
        HSplitView {
            VStack(spacing: 0) {
                WorkspaceServicePicker(selectedService: $selectedService, destination: $destination,
                                       showsCurrentPage: showsInstances) {
                    if showsInstances {
                        EC2ListActions(vm: ec2)
                            .disabled(isNavigating)
                    }
                }
                resourceList()
                    .disabled(destination == .resources && isNavigating)
            }
            .frame(minWidth: 280, idealWidth: 300, maxWidth: 420, maxHeight: .infinity)
            .background(WorkspaceTheme.nav)
            detail()
                .frame(minWidth: 480, idealWidth: 800, maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)
                .background(WorkspaceTheme.paper)
        }
    }
}

struct WorkspaceServicePicker<Actions: View>: View {
    @Environment(\.locale) private var locale
    @Binding var selectedService: AWSService
    @Binding var destination: WorkspaceDestination
    var showsCurrentPage = true
    @ViewBuilder var actions: () -> Actions
    @State private var presented = false

    private var title: String {
        // Other resource lists already display their own page title in the search toolbar.
        if !showsCurrentPage { return "Services and workspaces" }
        switch destination {
        case .resources: return selectedService == .ec2 ? "EC2 Instances" : selectedService.rawValue
        case .favorites: return "Favorites"
        case .recents: return "Recent"
        case .costs: return "Costs"
        case .health: return "Health"
        }
    }

    var body: some View {
        HStack(spacing: WorkspaceLayout.controlSpacing) {
            Button { presented.toggle() } label: {
                HStack(spacing: WorkspaceLayout.controlSpacing) {
                    Image(systemName: "square.grid.2x2").foregroundStyle(WorkspaceTheme.accent)
                    Text(L10n.text(title, locale: locale))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkspaceTheme.ink)
                        .lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption).foregroundStyle(WorkspaceTheme.muted)
                }
                .frame(minHeight: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("workspace.showServices")
            .accessibilityHint(L10n.text("Switch service or workspace", locale: locale))
            .help(L10n.text("Switch service or workspace", locale: locale))
            .popover(isPresented: $presented, arrowEdge: .bottom) {
                ServiceSidebarView(selectedService: $selectedService, destination: $destination) {
                    presented = false
                }
                .frame(height: WorkspaceLayout.sidebarHeight)
            }
            Spacer(minLength: 0)
            actions()
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, WorkspaceLayout.contextSpacing)
    }
}

private struct EC2ListActions: View {
    @Environment(\.locale) private var locale
    @ObservedObject var vm: EC2ViewModel

    var body: some View {
        HStack(spacing: WorkspaceLayout.contextSpacing) {
            ListRefreshControls(title: "EC2 Instances", isLoading: vm.isLoading,
                                onRefresh: { vm.refresh() }, onCancel: { vm.cancelLoading() })
            Button { vm.favoritesOnly.toggle() } label: {
                Image(systemName: vm.favoritesOnly ? "star.fill" : "star")
                    .foregroundStyle(vm.favoritesOnly ? WorkspaceTheme.star : WorkspaceTheme.muted)
                    .frame(width: 24, height: 30)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("ec2.favoritesOnly")
            .accessibilityAddTraits(vm.favoritesOnly ? .isSelected : [])
            .accessibilityLabel(L10n.text("Show favorite instances only", locale: locale))
            .help(L10n.text(vm.favoritesOnly ? "Show all instances" : "Show favorite instances only", locale: locale))
        }
        .buttonStyle(.plain)
        .foregroundStyle(WorkspaceTheme.muted)
    }
}

// Keep expansion in sync even when a shortcut or a saved resource bypasses the popover.
extension View {
    func trackServiceGroup(_ service: AWSService, in destination: WorkspaceDestination,
                           defaults: UserDefaults = .standard) -> some View {
        let visibleService = destination == .resources ? service : nil
        return onChange(of: visibleService) { selection in
            if selection?.isEC2Service == true { defaults.set(true, forKey: "sidebar.ec2Expanded") }
            if selection?.isCloudWatchService == true { defaults.set(true, forKey: "sidebar.cloudWatchExpanded") }
        }
    }
}
