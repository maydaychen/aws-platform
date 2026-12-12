import AppKit
import SwiftUI

@main
struct AWSPlatformApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var favoritesVM = FavoritesViewModel()
    @StateObject private var recentsVM = RecentResourcesViewModel()
    @StateObject private var languageSettings = LanguageSettings()
    @StateObject private var updates = AppUpdateController.shared
    @StateObject private var cliUpdates = AWSCLIUpdateViewModel()
    @AppStorage("workspaceAppearance") private var appearance = "system"

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup(id: MainWindowLifecycle.sceneID) {
            ContentView()
                .modifier(MainWindowLifecycle(appDelegate: appDelegate))
                .environmentObject(favoritesVM)
                .environmentObject(recentsVM)
                .environment(\.locale, languageSettings.locale)
                .frame(minWidth: WorkspaceLayout.minimumWindowWidth, minHeight: 600)
                .preferredColorScheme(colorScheme)
                .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
                    languageSettings.refreshSystemLanguages()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    languageSettings.refreshSystemLanguages()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            MainWindowCommands(locale: languageSettings.locale)
        }

        Settings {
            SettingsView(settings: languageSettings, updates: updates, transfers: updates.transfers,
                         cliUpdates: cliUpdates)
                .environment(\.locale, languageSettings.locale)
                .preferredColorScheme(colorScheme)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var reopenMainWindow: (() -> Void)?

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag, let reopenMainWindow else { return true }
        reopenMainWindow()
        return false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        Task {
            await S3UploadLease.cleanupOrphans()
            await SSMScriptLease.cleanupOrphans()
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        TransferActivity.shared.postponeTermination {
            sender.reply(toApplicationShouldTerminate: true)
        } ? .terminateLater : .terminateNow
    }
}

private struct MainWindowLifecycle: ViewModifier {
    static let sceneID = "main"
    @Environment(\.openWindow) private var openWindow
    let appDelegate: AppDelegate

    func body(content: Content) -> some View {
        content.onAppear {
            let action = openWindow
            // Keep the scene action available after the last window's view disappears.
            appDelegate.reopenMainWindow = { action(id: Self.sceneID) }
        }
    }
}

private struct OpenQuickJumpKey: FocusedValueKey {
    typealias Value = @MainActor () -> Void
}

private struct OpenWorkspaceKey: FocusedValueKey {
    typealias Value = @MainActor (WorkspaceDestination) -> Void
}

extension FocusedValues {
    var openWorkspace: (@MainActor (WorkspaceDestination) -> Void)? {
        get { self[OpenWorkspaceKey.self] }
        set { self[OpenWorkspaceKey.self] = newValue }
    }

    var openQuickJump: (@MainActor () -> Void)? {
        get { self[OpenQuickJumpKey.self] }
        set { self[OpenQuickJumpKey.self] = newValue }
    }
}

private struct MainWindowCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.openQuickJump) private var openQuickJump
    @FocusedValue(\.openWorkspace) private var openWorkspace
    let locale: Locale

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button(L10n.text("New Window", locale: locale)) {
                openWindow(id: MainWindowLifecycle.sceneID)
            }
            .keyboardShortcut("n")
        }
        CommandGroup(after: .textEditing) {
            Button(L10n.text("Quick Jump…", locale: locale)) {
                openQuickJump?()
            }
            .keyboardShortcut("k", modifiers: .command)
            .disabled(openQuickJump == nil)
        }
        CommandGroup(after: .sidebar) {
            Group {
                Button(L10n.text("Favorites", locale: locale)) { openWorkspace?(.favorites) }
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                Button(L10n.text("Recent", locale: locale)) { openWorkspace?(.recents) }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                Button(L10n.text("Costs", locale: locale)) { openWorkspace?(.costs) }
                    .keyboardShortcut("b", modifiers: [.command, .shift])
            }
            .disabled(openWorkspace == nil)
        }
    }
}
