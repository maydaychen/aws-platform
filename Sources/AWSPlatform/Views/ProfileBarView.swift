import AppKit
import SwiftUI

struct ProfileBarView: View {
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("workspaceAppearance") private var appearance = "system"
    @ObservedObject var vm: ProfileViewModel
    let onRetry: () -> Void
    var onLogin: () -> Void = {}
    var onCancelLogin: () -> Void = {}
    var showsResourceRegion = true
    var globalScopeMessage = "Global service · Current account"
    var onQuickJump: () -> Void = {}
    @Binding var identityPresented: Bool
    @State private var isCustomRegionPresented = false
    @State private var customRegion = ""
    @State private var regionError: String?

    var body: some View {
        HStack(spacing: 20) {
            Text(L10n.text("AWS Platform", locale: locale))
                .font(.system(size: 15, weight: .semibold))
                .fixedSize()
                .frame(minWidth: 116, maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .overlay(TitleBarDragArea())
                .layoutPriority(-2)
            quickJumpButton
            identityButton
            Rectangle().fill(WorkspaceTheme.border).frame(width: 1, height: 17)
            regionControls
            appearanceButton
        }
        .font(.body.weight(.medium))
        .foregroundStyle(WorkspaceTheme.ink)
        .padding(.leading, 80)
        .padding(.trailing, 20)
        .frame(height: 66)
        .background(WorkspaceTheme.bar)
    }

    private var quickJumpButton: some View {
        Button(action: onQuickJump) {
            HStack(spacing: WorkspaceLayout.controlSpacing) {
                Image(systemName: "magnifyingglass")
                Text(L10n.text("Quick Jump", locale: locale)).lineLimit(1)
                Spacer(minLength: 0)
                Text("⌘K").font(.caption)
            }
            .font(.callout)
            .foregroundStyle(WorkspaceTheme.muted)
            .padding(.horizontal, 10)
            .frame(minWidth: 142, idealWidth: 188, maxWidth: 188, minHeight: 32)
            .background(WorkspaceTheme.line, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .layoutPriority(-1)
        .accessibilityIdentifier("workspace.quickJump")
        .accessibilityLabel(L10n.text("Quick Jump", locale: locale))
        .help(L10n.text("Quick Jump (⌘K)", locale: locale))
    }

    private var identityButton: some View {
        let title = vm.selectedProfile?.name ?? L10n.text("Select profile", locale: locale)
        let help = [title, vm.selectedProfile.map(vm.profileSubtitle), statusTitle]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
        return Button { identityPresented.toggle() } label: {
            HStack(spacing: WorkspaceLayout.controlSpacing) {
                if vm.isSigningIn || vm.isLoadingConfiguration || vm.isValidatingProfile {
                    ProgressView().controlSize(.small)
                } else if vm.isProfileReady {
                    Image(systemName: "checkmark.shield").foregroundStyle(WorkspaceTheme.success)
                } else if case .failed = vm.profileStatus {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                } else {
                    Image(systemName: "person.crop.circle").foregroundStyle(WorkspaceTheme.muted)
                }
                Text(title).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.caption).foregroundStyle(WorkspaceTheme.muted)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.text("Query identity · Profile", locale: locale))
        .accessibilityValue(help)
        .accessibilityIdentifier("workspace.profile")
        .help(help)
        .popover(isPresented: $identityPresented, arrowEdge: .bottom) {
            ProfileIdentityPanel(vm: vm, onRetry: onRetry, onLogin: onLogin, onCancelLogin: onCancelLogin)
                .onExitCommand { identityPresented = false }
                .onChange(of: vm.isProfileReady) { ready in
                    if ready { identityPresented = false }
                }
        }
    }

    private var statusTitle: String {
        if vm.isSigningIn { return L10n.text("Waiting for browser authorization…", locale: locale) }
        if vm.isLoadingConfiguration { return L10n.text("Reload Config", locale: locale) }
        switch vm.profileStatus {
        case .idle:
            return L10n.text(vm.selectedProfile == nil ? "No profile selected" : "Profile not verified", locale: locale)
        case .valid:
            return L10n.text("Profile verified", locale: locale)
        case .checking:
            return L10n.text("Checking connection…", locale: locale)
        case .failed:
            return L10n.text(vm.requiresSSOLogin ? "Login required" : "Connection failed", locale: locale)
        }
    }

    @ViewBuilder
    private var regionControls: some View {
        if showsResourceRegion {
            Menu {
                Picker(L10n.text("Region", locale: locale), selection: $vm.selectedRegion) {
                    ForEach(vm.availableRegions, id: \.self) { region in
                        Text(AWSRegionCatalog.displayName(for: region, locale: locale)).tag(region)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Button(L10n.text("Enter another AWS region", locale: locale)) {
                    customRegion = vm.selectedRegion
                    regionError = nil
                    isCustomRegionPresented = true
                }
            } label: {
                // AppKit menus retain only the first text node of a custom label.
                Label(AWSRegionCatalog.displayName(for: vm.selectedRegion, locale: locale), systemImage: "globe")
                    .lineLimit(1)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .layoutPriority(1)
            .accessibilityIdentifier("workspace.region")
            .accessibilityLabel(L10n.text("Query region", locale: locale))
            .accessibilityValue(AWSRegionCatalog.displayName(for: vm.selectedRegion, locale: locale))
            .help(AWSRegionCatalog.displayName(for: vm.selectedRegion, locale: locale))
            .disabled(vm.selectedProfile == nil || vm.isSigningIn)
            .popover(isPresented: $isCustomRegionPresented) {
                VStack(alignment: .leading, spacing: WorkspaceLayout.contextSpacing) {
                    Text(L10n.text("AWS Region", locale: locale)).font(.headline)
                    TextField(L10n.text("Region code", locale: locale), text: $customRegion)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(applyCustomRegion)
                    if let regionError {
                        Text(L10n.text(regionError, locale: locale)).font(.caption).foregroundColor(.orange)
                    }
                    Button(L10n.text("Use Region", locale: locale), action: applyCustomRegion)
                }
                .padding()
                .frame(width: 280)
                .onExitCommand { isCustomRegionPresented = false }
            }
        } else {
            Label(L10n.text(globalScopeMessage, locale: locale), systemImage: "globe")
                .font(.callout).foregroundStyle(WorkspaceTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var appearanceButton: some View {
        let dark = colorScheme == .dark
        let title = L10n.text(dark ? "Switch to Mist Silver" : "Switch to Space Blue", locale: locale)
        return Button { appearance = dark ? "light" : "dark" } label: {
            Image(systemName: dark ? "sun.max" : "moon")
        }
        .workspaceIconButton()
        .accessibilityLabel(title)
        .help(title)
    }

    private func applyCustomRegion() {
        if vm.selectCustomRegion(customRegion) {
            isCustomRegionPresented = false
        } else {
            regionError = "Enter a region code such as eu-central-2."
        }
    }
}

private struct TitleBarDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }

    func makeNSView(context: Context) -> DragView { DragView() }
    func updateNSView(_ nsView: DragView, context: Context) {}
}

struct ProfileIdentityPanel: View {
    @Environment(\.locale) private var locale
    @ObservedObject var vm: ProfileViewModel
    let onRetry: () -> Void
    let onLogin: () -> Void
    let onCancelLogin: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: WorkspaceLayout.contextSpacing) {
            HStack {
                Text(L10n.text("Query identity · Profile", locale: locale)).font(.headline)
                Spacer()
                Button(L10n.text(vm.selectedProfile == nil ? "Reload Config" : "Retry Connection", locale: locale),
                       action: onRetry)
                    .disabled(vm.isLoadingConfiguration || vm.isValidatingProfile || vm.isSigningIn)
                    .help(L10n.text("Reload profiles and revalidate credentials after signing in", locale: locale))
            }
            sourcePicker
            ViewThatFits(in: .vertical) {
                status.fixedSize(horizontal: false, vertical: true)
                ScrollView { status }.frame(height: 132)
            }
            .frame(maxHeight: 132, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            if !vm.isSigningIn, !vm.availableProfiles.isEmpty {
                Divider()
                ProfilePickerView(vm: vm)
                    .id(vm.profileSource)
            }
        }
        .padding(WorkspaceLayout.contextGroupSpacing)
        .frame(width: WorkspaceLayout.profilePopoverWidth)
        .frame(maxHeight: 520)
    }

    private var sourcePicker: some View {
        HStack(spacing: WorkspaceLayout.controlSpacing) {
            Picker(L10n.text("Select profile source", locale: locale), selection: Binding(
                get: { vm.profileSource }, set: { vm.selectSource($0) }
            )) {
                Text(L10n.text("Select profile source", locale: locale)).tag(Optional<AWSProfileSource>.none)
                ForEach(vm.sessions) { session in
                    Text(session.name).tag(Optional(AWSProfileSource.session(session.id)))
                }
                Divider()
                Text(L10n.text("Other profiles", locale: locale)).tag(Optional(AWSProfileSource.other))
            }
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .help(vm.selectedSession?.name ?? L10n.text("Select profile source", locale: locale))
            if vm.isSigningIn {
                Button(L10n.text("Cancel Login", locale: locale), action: onCancelLogin)
                    .fixedSize()
            } else if vm.selectedSession != nil {
                Button(L10n.text("SSO Login", locale: locale), action: onLogin)
                    .fixedSize()
                    .disabled(!vm.canSignIn)
                    .help(L10n.text("Sign in to this session. Choose a profile afterwards to load resources.", locale: locale))
            }
        }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: WorkspaceLayout.controlSpacing) {
            profileStatusView
            if vm.isSigningIn {
                Text(L10n.text("Complete SSO authorization in your browser. This may take up to 5 minutes. If no browser opens, cancel and sign in from Terminal.", locale: locale))
                    .font(.caption).foregroundColor(.secondary)
            } else if let error = vm.configurationError {
                NoticeBanner(message: error.localizedDescription)
            } else if let message = vm.loginMessage {
                NoticeBanner(message: message)
            } else if case .failed(let message) = vm.profileStatus {
                NoticeBanner(message: message)
            } else if vm.selectedProfile == nil {
                Text(L10n.text(vm.selectionPrompt, locale: locale)).font(.caption).foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var profileStatusView: some View {
        if vm.isSigningIn {
            progressStatus("Waiting for browser authorization…")
        } else if vm.isLoadingConfiguration {
            progressStatus("Reload Config")
        } else {
            switch vm.profileStatus {
            case .idle:
                if let session = vm.selectedSession, vm.signedInSessionID == session.id {
                    Label(L10n.text("Session signed in · Select profile", locale: locale), systemImage: "checkmark.circle")
                        .font(.caption).foregroundColor(.green)
                } else {
                    Label(L10n.text(vm.selectedProfile == nil ? "No profile selected" : "Profile not verified", locale: locale), systemImage: "circle.dotted")
                        .font(.caption).foregroundColor(.secondary)
                }
            case .checking:
                progressStatus("Checking connection…")
                    .help(L10n.text("Checking AWS profile", locale: locale))
            case .valid(let identity):
                verifiedIdentity(identity)
            case .failed(let message):
                Label(L10n.text(vm.requiresSSOLogin ? "Login required" : "Connection failed", locale: locale), systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundColor(.orange)
                    .help(L10n.text(message, locale: locale))
            }
        }
    }

    private func progressStatus(_ message: String) -> some View {
        HStack(spacing: WorkspaceLayout.controlSpacing) {
            ProgressView().controlSize(.small)
            Text(L10n.text(message, locale: locale)).font(.caption).foregroundColor(.secondary)
        }
    }

    private func verifiedIdentity(_ identity: AWSIdentity) -> some View {
        let summary = ProfileIdentitySummary(identity: identity)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: WorkspaceLayout.controlSpacing) {
                verifiedLabel
                identityText(summary).fixedSize()
            }
            VStack(alignment: .leading, spacing: WorkspaceLayout.contextGroupTitleSpacing) {
                verifiedLabel
                identityText(summary)
            }
        }
        .help("\(identity.account)\n\(identity.arn)")
    }

    private var verifiedLabel: some View {
        Label(L10n.text("Profile verified", locale: locale), systemImage: "checkmark.circle")
            .font(.caption).foregroundColor(.green).fixedSize()
    }

    private func identityText(_ summary: ProfileIdentitySummary) -> some View {
        Text("\(L10n.text("Account", locale: locale)) \(summary.account) · \(L10n.text(summary.principalLabel, locale: locale)) \(summary.principal)")
            .font(.caption.monospacedDigit()).foregroundColor(.secondary)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}
