import SwiftUI

struct ProfilePickerView: View {
    @Environment(\.locale) private var locale
    @ObservedObject var vm: ProfileViewModel
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var hoveredID: AWSProfile.ID?
    @State private var highlightedID: AWSProfile.ID?

    private var profiles: [AWSProfile] { vm.filteredProfiles(matching: query) }

    private var searchField: some View {
        let placeholder = L10n.text("Search profiles, account IDs or roles", locale: locale)
        let shape = RoundedRectangle(cornerRadius: WorkspaceLayout.actionRadius, style: .continuous)
        return HStack(spacing: WorkspaceLayout.controlSpacing) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(WorkspaceTheme.muted)
                .accessibilityHidden(true)
            TextField(placeholder, text: $query, prompt: Text(placeholder).foregroundColor(WorkspaceTheme.sub))
                .textFieldStyle(.plain)
                .foregroundColor(WorkspaceTheme.ink)
                .focused($searchFocused)
                .accessibilityIdentifier("profile.search")
        }
        .font(.system(size: 14))
        .padding(.horizontal, WorkspaceLayout.contextSpacing)
        .frame(minHeight: WorkspaceLayout.profileSearchHeight)
        .background(WorkspaceTheme.glass, in: shape)
        .overlay(shape.strokeBorder(searchFocused ? WorkspaceTheme.accent : WorkspaceTheme.border))
        .contentShape(shape)
        .onTapGesture { searchFocused = true }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WorkspaceLayout.controlSpacing) {
            searchField
                .onSubmit {
                    if let highlightedID, profiles.contains(where: { $0.id == highlightedID }) {
                        vm.selectProfile(id: highlightedID)
                    } else if profiles.count == 1 {
                        vm.selectProfile(id: profiles[0].id)
                    }
                }
            ScrollViewReader { proxy in
                List {
                    Button { vm.selectProfile(id: nil) } label: {
                        Label(L10n.text("Clear profile selection", locale: locale), systemImage: "minus.circle")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    ForEach(profiles) { profile in
                        let subtitle = vm.profileSubtitle(profile)
                        let isKeyboardHighlighted = highlightedID == profile.id
                        let isHovered = hoveredID == profile.id
                        let backgroundColor: Color = isKeyboardHighlighted
                            ? Color.accentColor.opacity(0.14)
                            : (isHovered ? Color.primary.opacity(0.06) : Color.clear)
                        Button { vm.selectProfile(id: profile.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(profile.name).fontWeight(.medium)
                                        .lineLimit(1).truncationMode(.middle)
                                    if !subtitle.isEmpty {
                                        Text(subtitle).font(.caption).foregroundColor(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                                Spacer(minLength: 0)
                                if vm.selectedProfileID == profile.id { Image(systemName: "checkmark").foregroundColor(.accentColor) }
                            }
                            .padding(.horizontal, WorkspaceLayout.selectionRowHorizontalPadding)
                            .padding(.vertical, 4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(backgroundColor, in: RoundedRectangle(cornerRadius: WorkspaceLayout.selectionCornerRadius))
                            .contentShape(Rectangle())
                        }
                        .id(profile.id)
                        .buttonStyle(.plain)
                        .help([profile.name, subtitle].filter { !$0.isEmpty }.joined(separator: "\n"))
                        .onHover { hovering in
                            hoveredID = hovering ? profile.id : (hoveredID == profile.id ? nil : hoveredID)
                        }
                    }
                }
                .listStyle(.inset)
                .frame(idealHeight: WorkspaceLayout.profileListHeight, maxHeight: WorkspaceLayout.profileListHeight)
                .onChange(of: highlightedID) { id in
                    if let id { proxy.scrollTo(id) }
                }
            }
            .onMoveCommand(perform: moveSelection)
            if profiles.isEmpty {
                Text(L10n.text("No matching profiles", locale: locale)).font(.caption).foregroundColor(.secondary)
            }
        }
        .onMoveCommand(perform: moveSelection)
        .onAppear { searchFocused = true }
        .onChange(of: query) { _ in
            if profiles.isEmpty {
                highlightedID = nil
            } else if let current = highlightedID, !profiles.contains(where: { $0.id == current }) {
                highlightedID = profiles.first?.id
            }
        }
    }

    private func moveSelection(_ direction: MoveCommandDirection) {
        guard !profiles.isEmpty else { return }
        let currentIndex = highlightedID.flatMap { id in profiles.firstIndex { $0.id == id } }
            ?? vm.selectedProfileID.flatMap { id in profiles.firstIndex { $0.id == id } }
        let nextIndex: Int
        switch direction {
        case .down:
            nextIndex = currentIndex.map { min($0 + 1, profiles.count - 1) } ?? 0
        case .up:
            nextIndex = currentIndex.map { max($0 - 1, 0) } ?? (profiles.count - 1)
        default:
            return
        }
        highlightedID = profiles[nextIndex].id
    }
}
