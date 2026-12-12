import SwiftUI

struct WorkspaceConnectionView: View {
    @Environment(\.locale) private var locale
    @ObservedObject var vm: ProfileViewModel
    let onOpenIdentity: () -> Void

    private var message: (title: String, description: String?) {
        if vm.isLoadingConfiguration { return ("Loading…", nil) }
        if vm.isSigningIn { return ("Waiting for browser authorization…", nil) }
        if vm.isValidatingProfile || vm.profileStatus == .checking { return ("Checking AWS profile", nil) }
        if let error = vm.configurationError { return ("Configuration error", error.localizedDescription) }
        if let message = vm.loginMessage { return ("SSO Login", message) }
        if case .failed(let message) = vm.profileStatus {
            return (vm.requiresSSOLogin ? "Login required" : "Connection failed", message)
        }
        if vm.selectedProfile != nil { return ("Profile not verified", nil) }
        return ("No profile selected", vm.selectionPrompt)
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            prompt.fixedSize(horizontal: false, vertical: true)
            ScrollView { prompt }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var prompt: some View {
        let state = message
        return VStack(spacing: WorkspaceLayout.contextGroupSpacing) {
            if vm.isValidatingProfile || vm.isLoadingConfiguration || vm.isSigningIn {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "person.crop.circle")
                    .font(.largeTitle)
                    .foregroundStyle(WorkspaceTheme.accent)
            }
            Text(L10n.text(state.title, locale: locale))
                .font(.title2.weight(.semibold))
                .foregroundStyle(WorkspaceTheme.ink)
            if let description = state.description {
                Text(L10n.text(description, locale: locale))
                    .foregroundStyle(WorkspaceTheme.muted)
                    .textSelection(.enabled)
            }
            Button(L10n.text("Manage profiles", locale: locale), action: onOpenIdentity)
                .controlSize(.large)
                .accessibilityIdentifier("workspace.manageProfiles")
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: WorkspaceLayout.profilePopoverWidth)
        .padding()
        .frame(maxWidth: .infinity)
    }
}
