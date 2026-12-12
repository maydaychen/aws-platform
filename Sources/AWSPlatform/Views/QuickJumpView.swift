import SwiftUI

struct QuickJumpView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    let items: [QuickJumpItem]
    let isProfileReady: Bool
    let scopeSummary: String?
    let currentRegion: String?
    let onSelect: (QuickJumpAction) -> Void

    @State private var query = ""
    @State private var selectedID: String?
    @FocusState private var isSearchFocused: Bool

    private var filteredItems: [QuickJumpItem] {
        QuickJumpMatcher.filter(
            items: items,
            query: query,
            isProfileReady: isProfileReady,
            currentRegion: currentRegion,
            locale: locale
        )
    }

    private var groupedSections: [(section: QuickJumpSection, items: [QuickJumpItem])] {
        let current = filteredItems
        return QuickJumpSection.allCases.compactMap { section in
            let sectionItems = current.filter { $0.section == section }
            return sectionItems.isEmpty ? nil : (section, sectionItems)
        }
    }

    private var displayItems: [QuickJumpItem] {
        groupedSections.flatMap(\.items)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            resultsList
            Divider()
            footer
        }
        .frame(width: 560, height: 420)
        .background(WorkspaceTheme.glass)
        .background(keyboardShortcuts)
        .onAppear {
            selectedID = displayItems.first?.id
            isSearchFocused = true
        }
        .onChange(of: query) { _ in
            selectedID = displayItems.first?.id
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(WorkspaceTheme.muted)
                TextField(
                    L10n.text("Jump to loaded resources, favorites, recent history, or services…", locale: locale),
                    text: $query
                )
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($isSearchFocused)
                .onSubmit { activateSelection() }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(WorkspaceTheme.muted)
                    }
                    .buttonStyle(.plain)
                    .help(L10n.text("Clear search", locale: locale))
                    .accessibilityLabel(L10n.text("Clear search", locale: locale))
                }
            }
            if let scopeSummary {
                Text(scopeSummary)
                    .font(.caption)
                    .foregroundColor(WorkspaceTheme.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text(L10n.text("Select and verify a profile to include loaded resources and ID lookup.", locale: locale))
                    .font(.caption)
                    .foregroundColor(WorkspaceTheme.muted)
            }
        }
        .padding(14)
        .background(WorkspaceTheme.bar)
    }

    @ViewBuilder
    private var resultsList: some View {
        let sections = groupedSections
        if sections.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.title2)
                    .foregroundColor(WorkspaceTheme.muted)
                Text(L10n.text("No matching loaded resources, favorites, or services.", locale: locale))
                    .font(.callout)
                    .foregroundColor(WorkspaceTheme.muted)
                if !isProfileReady {
                    Text(L10n.text("Select a profile first to search resources and paste AWS IDs.", locale: locale))
                        .font(.caption)
                        .foregroundColor(WorkspaceTheme.muted)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(sections, id: \.section) { group in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.text(group.section.title, locale: locale))
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(WorkspaceTheme.muted)
                                    .padding(.horizontal, 10)
                                ForEach(group.items) { item in
                                    row(item)
                                        .id(item.id)
                                }
                            }
                        }
                    }
                    .padding(10)
                }
                .onChange(of: selectedID) { id in
                    guard let id else { return }
                    proxy.scrollTo(id)
                }
            }
        }
    }

    private func row(_ item: QuickJumpItem) -> some View {
        let isSelected = item.id == selectedID
        return Button {
            activate(item)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.systemImage)
                    .foregroundColor(isSelected ? WorkspaceTheme.accent : WorkspaceTheme.muted)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.body)
                        .foregroundColor(WorkspaceTheme.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.caption.monospaced())
                            .foregroundColor(WorkspaceTheme.muted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Spacer(minLength: 8)
                Text(item.badge)
                    .font(.caption2.weight(.medium))
                    .foregroundColor(WorkspaceTheme.muted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(WorkspaceTheme.line, in: RoundedRectangle(cornerRadius: 4))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? WorkspaceTheme.active : Color.clear,
                        in: RoundedRectangle(cornerRadius: WorkspaceLayout.selectionCornerRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering { selectedID = item.id }
        }
    }

    private var footer: some View {
        HStack {
            Text(L10n.text("Searches loaded data and local history only without extra AWS queries.", locale: locale))
                .font(.caption)
                .foregroundColor(WorkspaceTheme.muted)
            Spacer()
            Button(L10n.text("Close", locale: locale)) {
                dismiss()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(WorkspaceTheme.bar)
    }

    private var keyboardShortcuts: some View {
        Group {
            Button("") { moveSelection(by: 1) }
                .keyboardShortcut(.downArrow, modifiers: [])
            Button("") { moveSelection(by: -1) }
                .keyboardShortcut(.upArrow, modifiers: [])
            Button("") { dismiss() }
                .keyboardShortcut(.escape, modifiers: [])
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func moveSelection(by delta: Int) {
        let items = displayItems
        guard !items.isEmpty else {
            selectedID = nil
            return
        }
        guard let currentID = selectedID,
              let index = items.firstIndex(where: { $0.id == currentID }) else {
            selectedID = items.first?.id
            return
        }
        let nextIndex = max(0, min(items.count - 1, index + delta))
        selectedID = items[nextIndex].id
    }

    private func activateSelection() {
        let items = displayItems
        guard let target = items.first(where: { $0.id == selectedID }) ?? items.first else { return }
        activate(target)
    }

    private func activate(_ item: QuickJumpItem) {
        dismiss()
        onSelect(item.action)
    }
}
