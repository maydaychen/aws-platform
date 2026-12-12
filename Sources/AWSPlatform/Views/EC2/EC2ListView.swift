import SwiftUI

private extension WorkspaceLayout {
    static let instanceSearchHeight: CGFloat = 38
    static let instanceRowHeight: CGFloat = 70
    static let instanceRowRadius: CGFloat = 12
    static let instanceStatusSize: CGFloat = 7
}

struct EC2ListView: View {
    @Environment(\.locale) private var locale
    @ObservedObject var vm: EC2ViewModel
    var isFavorite: (EC2InstanceModel) -> Bool = { _ in false }
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool
    @State private var hoveredFilter: String?

    var body: some View {
        let rows = vm.visibleInstances(isFavorite: isFavorite)
        VStack(spacing: 0) {
            searchField
                .onSubmit {
                    guard let first = rows.first else { return }
                    vm.selectedInstance = first
                    listFocused = true
                }
            quickFilters
            if vm.isStale {
                NoticeBanner(message: "Showing previously loaded EC2 instances; they may be out of date.")
                if let error = vm.error { NoticeBanner(message: error) }
            }
            if !vm.isLoading, !vm.isStale, let error = vm.error {
                EmptyStateView(text: error, icon: "exclamationmark.triangle")
            } else if !vm.isLoading && rows.isEmpty {
                if vm.instances.isEmpty {
                    EmptyStateView(text: "No EC2 instances in this region", icon: "server.rack")
                } else {
                    VStack(spacing: WorkspaceLayout.contextSpacing) {
                        Text(L10n.text("No matching instances. Try another search or filter.", locale: locale))
                            .foregroundColor(WorkspaceTheme.muted)
                            .multilineTextAlignment(.center)
                        Button(L10n.text("Clear filters", locale: locale)) { vm.resetFilters() }
                            .buttonStyle(.link)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                instanceList(rows)
            }
            ResourceListFooter(visible: rows.count, total: vm.instances.count)
                .padding(.horizontal, WorkspaceLayout.controlSpacing)
                .padding(.bottom, WorkspaceLayout.listVerticalPadding)
        }
        .background(WorkspaceTheme.nav)
    }

    private var searchField: some View {
        let placeholder = L10n.text("Name, ID or IP", locale: locale)
        let shape = RoundedRectangle(cornerRadius: WorkspaceLayout.actionRadius, style: .continuous)
        return HStack(spacing: WorkspaceLayout.controlSpacing) {
            Button { searchFocused = true } label: {
                Image(systemName: "magnifyingglass")
            }
            .keyboardShortcut("f", modifiers: .command)
            .help(L10n.text("Search", locale: locale))
            .accessibilityLabel(L10n.text("Search", locale: locale))
            TextField(placeholder, text: $vm.searchText, prompt: Text(placeholder).foregroundColor(WorkspaceTheme.sub))
                .textFieldStyle(.plain)
                .foregroundColor(WorkspaceTheme.ink)
                .focused($searchFocused)
                .accessibilityIdentifier("ec2-search")
            if !vm.searchText.isEmpty {
                Button {
                    vm.searchText = ""
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .help(L10n.text("Clear search", locale: locale))
                .accessibilityLabel(L10n.text("Clear search", locale: locale))
            }
        }
        .buttonStyle(.plain)
        .foregroundColor(WorkspaceTheme.muted)
        .padding(.horizontal, WorkspaceLayout.contextSpacing)
        .frame(minHeight: WorkspaceLayout.instanceSearchHeight)
        .background(WorkspaceTheme.glass, in: shape)
        .overlay(shape.strokeBorder(searchFocused ? WorkspaceTheme.accent : WorkspaceTheme.border))
        .padding(.horizontal, WorkspaceLayout.listHorizontalPadding + WorkspaceLayout.controlSpacing)
    }

    private var quickFilters: some View {
        let otherStates = vm.otherStates
        return VStack(alignment: .leading, spacing: WorkspaceLayout.quickFilterSpacing) {
            HStack(spacing: WorkspaceLayout.quickFilterSpacing) {
                filterButton("All", state: "All")
                filterButton("Running", state: "running")
                filterButton("Stopped", state: "stopped")
                if !otherStates.isEmpty {
                    Menu {
                        ForEach(otherStates, id: \.self) { state in
                            let count = vm.loadedCount(for: state, isFavorite: isFavorite)
                            Button { vm.stateFilter = state } label: {
                                if vm.stateFilter == state {
                                    Label("\(state) (\(count))", systemImage: "checkmark")
                                } else {
                                    Text("\(state) (\(count))")
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundColor(otherStates.contains(vm.stateFilter) ? WorkspaceTheme.accent : WorkspaceTheme.muted)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help(L10n.text("Other states", locale: locale))
                    .accessibilityLabel(L10n.text("Other states", locale: locale))
                    .accessibilityValue(otherStates.contains(vm.stateFilter) ? vm.stateFilter : "")
                    .accessibilityIdentifier("ec2-filter-other")
                }
            }
            if otherStates.contains(vm.stateFilter) {
                Text(L10n.format("State: %@", vm.stateFilter, locale: locale))
                    .foregroundColor(WorkspaceTheme.muted)
                    .textSelection(.enabled)
            }
        }
        .font(.callout)
        .padding(.horizontal, WorkspaceLayout.listHorizontalPadding)
        .padding(.vertical, WorkspaceLayout.listVerticalPadding)
    }

    private func filterButton(_ title: String, state: String) -> some View {
        let selected = vm.stateFilter == state
        let label = Text(L10n.text(title, locale: locale))
        let count = Text(String(vm.loadedCount(for: state, isFavorite: isFavorite))).font(.caption.monospacedDigit())
        return Button { vm.stateFilter = state } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: WorkspaceLayout.quickFilterSpacing) { label; count }
                VStack(spacing: 0) { label; count }
            }
            .fontWeight(selected ? .semibold : .regular)
            .foregroundColor(selected ? WorkspaceTheme.accent : WorkspaceTheme.muted)
            .padding(.vertical, WorkspaceLayout.controlSpacing)
            .frame(maxWidth: .infinity)
            .background(hoveredFilter == state ? WorkspaceTheme.line : .clear,
                        in: RoundedRectangle(cornerRadius: WorkspaceLayout.selectionCornerRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("ec2-filter-\(state)")
        .onHover { hovering in
            if hovering {
                hoveredFilter = state
            } else if hoveredFilter == state {
                hoveredFilter = nil
            }
        }
    }

    private func instanceList(_ rows: [EC2InstanceModel]) -> some View {
        let selectedID = vm.selectedInstance?.id
        let visibleID = rows.first { $0.id == selectedID }?.id
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: WorkspaceLayout.listRowSpacing) {
                    ForEach(rows) { instance in
                        EC2InstanceRow(instance: instance, selected: selectedID == instance.id) {
                            vm.selectedInstance = instance
                            listFocused = true
                        }
                    }
                }
                .padding(.horizontal, WorkspaceLayout.listHorizontalPadding)
            }
            .focusable()
            .focused($listFocused)
            .onMoveCommand { direction in
                guard !rows.isEmpty else { return }
                let index = rows.firstIndex { $0.id == selectedID }
                switch direction {
                case .up: vm.selectedInstance = rows[index.map { max($0 - 1, 0) } ?? rows.count - 1]
                case .down: vm.selectedInstance = rows[index.map { min($0 + 1, rows.count - 1) } ?? 0]
                default: break
                }
            }
            .onAppear {
                if let visibleID { proxy.scrollTo(visibleID, anchor: .center) }
            }
            .onChange(of: visibleID) { id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }
}

struct EC2InstanceRow: View {
    @Environment(\.locale) private var locale
    let instance: EC2InstanceModel
    let selected: Bool
    let select: () -> Void
    @State private var hovering = false

    static func description(for instance: EC2InstanceModel, locale: Locale) -> String {
        let ip = instance.privateIP ?? L10n.text("No private IP", locale: locale)
        let state = EC2DetailHeaderView.stateTitle(for: instance.state, locale: locale)
        return "\(instance.name) · \(instance.instanceId) · \(ip) · \(state)"
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WorkspaceLayout.instanceRowRadius, style: .continuous)
        let ip = instance.privateIP ?? L10n.text("No private IP", locale: locale)
        let description = Self.description(for: instance, locale: locale)
        Button(action: select) {
            HStack(spacing: WorkspaceLayout.contextSpacing) {
                Image(systemName: "cube")
                    .font(.title2.weight(.light))
                    .foregroundColor(selected ? WorkspaceTheme.accent : WorkspaceTheme.sub)
                VStack(alignment: .leading, spacing: WorkspaceLayout.listRowSpacing) {
                    Text(instance.name)
                        .font(.title3.weight(.medium))
                        .foregroundColor(WorkspaceTheme.ink)
                    Text(ip)
                        .font(.subheadline.monospaced())
                        .foregroundColor(WorkspaceTheme.muted)
                }
                .lineLimit(1)
                .truncationMode(.middle)
                Spacer(minLength: 0)
                Group {
                    if instance.state == "running" {
                        Circle().fill(WorkspaceTheme.success)
                    } else {
                        Circle().strokeBorder(WorkspaceTheme.sub)
                    }
                }
                .frame(width: WorkspaceLayout.instanceStatusSize, height: WorkspaceLayout.instanceStatusSize)
            }
            .padding(.horizontal, WorkspaceLayout.listHorizontalPadding)
            .frame(minHeight: WorkspaceLayout.instanceRowHeight)
            .background {
                if selected {
                    shape.fill(WorkspaceTheme.selectionGradient)
                        .overlay(shape.strokeBorder(WorkspaceTheme.ring))
                } else if hovering {
                    shape.fill(WorkspaceTheme.line)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(description)
        .accessibilityLabel(description)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
