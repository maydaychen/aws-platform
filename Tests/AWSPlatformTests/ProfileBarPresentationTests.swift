import AppKit
import SwiftUI
import XCTest
@testable import AWSPlatform

@MainActor
final class ProfileBarPresentationTests: XCTestCase {
    func testHeaderKeepsOneRowWithoutSelectingProfile() throws {
        let suite = "ProfileBarPresentation.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = ProfileViewModel(defaults: defaults, profileValidator: { _, _ in
            XCTFail("Resizing must not validate or query AWS")
            throw HealthError.invalidScope
        }, ssoLogin: { _, _ in XCTFail("Resizing must not sign in") })
        let session = "company-production-sso-session"
        vm.loadProfiles([
            AWSProfile(name: "production-platform-readonly-profile", region: "us-east-1", ssoStartURL: nil,
                       ssoRegion: nil, ssoAccountID: "111122223333", ssoRoleName: "ReadOnlyAccess", ssoSessionName: session)
        ], sessions: [AWSSOSession(name: session)])
        vm.selectSource(.session(session))
        for (language, scheme) in appearances {
            for width in [800.0, 1000.0, 1440.0, 2200.0] {
                try render(vm, language: language, scheme: scheme, width: width, showsRegion: true)
            }
            try render(vm, language: language, scheme: scheme, width: 800, showsRegion: false)
        }
        XCTAssertNil(vm.selectedProfileID)
        XCTAssertEqual(vm.selectedSession?.id, session)
        XCTAssertEqual(vm.profileStatus, .idle)
        for (language, scheme) in appearances {
            try renderPanel(vm, language: language, scheme: scheme)
        }
        XCTAssertNil(vm.selectedProfileID)
        vm.selectProfile(id: "production-platform-readonly-profile")
        for (language, scheme) in appearances {
            try render(vm, language: language, scheme: scheme, width: 800, showsRegion: true)
            try render(vm, language: language, scheme: scheme, width: 2200, showsRegion: true)
        }
        XCTAssertEqual(vm.selectedProfileID, "production-platform-readonly-profile")
        XCTAssertEqual(vm.profileStatus, .idle)
    }

    func testVerifiedIdentityAndFailureRenderingDoNotRevalidate() async throws {
        let suite = "ProfileBarStatus.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let identity = AWSIdentity(account: "111122223333",
                                   arn: "arn:aws:sts::111122223333:assumed-role/AWSReservedSSO_ProductionReadOnlyAccess_0123456789abcdef/user-session",
                                   userID: "offline-preview")
        var validations = 0
        let vm = ProfileViewModel(defaults: defaults, profileValidator: { _, _ in
            validations += 1
            return identity
        }, ssoLogin: { _, _ in XCTFail("Rendering status must not sign in") })
        vm.loadProfiles([
            AWSProfile(name: "production-readonly", region: "eu-central-1", ssoStartURL: nil,
                       ssoRegion: nil, ssoAccountID: nil, ssoRoleName: nil)
        ])
        vm.selectSource(.other)
        vm.selectProfile(id: "production-readonly")
        let configured = await vm.configureProvider()
        XCTAssertTrue(configured)
        let longError = String(repeating: "The selected Profile could not be verified. ", count: 20)
        for status in [ProfileStatus.valid(identity), .checking, .failed(longError)] {
            vm.profileStatus = status
            for (language, scheme) in appearances {
                try render(vm, language: language, scheme: scheme, width: 800, showsRegion: true)
                try renderPanel(vm, language: language, scheme: scheme)
            }
            XCTAssertEqual(vm.profileStatus, status)
            XCTAssertEqual(vm.selectedProfileID, "production-readonly")
        }
        XCTAssertEqual(validations, 1, "Rendering a profile must not trigger a new validation")
    }

    func testIdentitySummaryShowsRoleWithoutTemporarySessionName() {
        let summary = ProfileIdentitySummary(identity: AWSIdentity(
            account: "111122223333", arn: "arn:aws:sts::111122223333:assumed-role/ReadOnlyAccess/temporary-session", userID: "fixture"))
        XCTAssertEqual(summary.account, "111122223333")
        XCTAssertEqual(summary.principal, "ReadOnlyAccess")
        XCTAssertEqual(summary.principalLabel, "Role")
    }

    func testIdentitySummaryPreservesRolePathAndNonRoleIdentity() {
        let role = ProfileIdentitySummary(identity: AWSIdentity(
            account: "111122223333", arn: "arn:aws-cn:iam::111122223333:role/team/platform/Reader", userID: "fixture"))
        XCTAssertEqual(role.principal, "team/platform/Reader")
        XCTAssertEqual(role.principalLabel, "Role")
        for arn in ["arn:aws:iam::111122223333:user/team/operator", "arn:aws:iam::111122223333:root", "unrecognized-identity", "arn:aws:sts::111122223333:assumed-role//session"] {
            let summary = ProfileIdentitySummary(identity: AWSIdentity(account: "111122223333", arn: arn, userID: "fixture"))
            XCTAssertEqual(summary.principal, arn)
            XCTAssertEqual(summary.principalLabel, "Identity")
        }
    }

    private var appearances: [(String, ColorScheme)] {
        [("en", .light), ("en", .dark), ("zh-Hans", .light), ("zh-Hans", .dark)]
    }

    private func renderPanel(_ vm: ProfileViewModel, language: String, scheme: ColorScheme) throws {
        let root = ProfileIdentityPanel(vm: vm, onRetry: { XCTFail("Presentation must not retry") },
                                        onLogin: { XCTFail("Presentation must not sign in") },
                                        onCancelLogin: { XCTFail("Presentation must not cancel login") })
            .environment(\.locale, Locale(identifier: language))
            .environment(\.colorScheme, scheme)
        let view = NSHostingView(rootView: root)
        let size = view.fittingSize
        XCTAssertEqual(size.width, WorkspaceLayout.profilePopoverWidth, accuracy: 1)
        XCTAssertLessThanOrEqual(size.height, 520, "A long failure must fit below the title bar")
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -10000, y: -10000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = view
        window.orderBack(nil)
        defer { window.close() }
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        view.layoutSubtreeIfNeeded()
        let controls = controlFrames(in: view)
        let children = descendants(view)
        let search = try XCTUnwrap(children.compactMap { $0 as? NSTextField }.first)
        let searchFrame = controlFrame(search, in: view)
        let scrollViews = children.compactMap { $0 as? NSScrollView }
        if vm.selectedProfileID == nil {
            let list = try XCTUnwrap(scrollViews.first { controlFrame($0, in: view).minY >= searchFrame.maxY })
            XCTAssertEqual(list.bounds.height, WorkspaceLayout.profileListHeight, accuracy: 1,
                           "A short prompt must leave the full list height available")
            let searchBottom = controlFrame(list, in: view).minY - WorkspaceLayout.controlSpacing
            XCTAssertEqual(searchBottom - searchFrame.midY, WorkspaceLayout.profileSearchHeight / 2, accuracy: 1,
                           "Center the editable text in the taller Profile search field")
            func waitForSearchFocus(_ expected: Bool) -> Bool {
                let deadline = Date().addingTimeInterval(3)
                repeat {
                    RunLoop.current.run(until: Date().addingTimeInterval(0.01))
                    if (search.currentEditor() != nil) == expected { return true }
                } while Date() < deadline
                return false
            }
            XCTAssertTrue(waitForSearchFocus(true), "Wait for the initial automatic focus before resigning")
            XCTAssertTrue(window.makeFirstResponder(nil))
            XCTAssertTrue(waitForSearchFocus(false), "Search must lose focus before the click")
            let point = view.convert(NSPoint(x: searchFrame.midX, y: searchBottom - 4), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let click = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0))
                window.sendEvent(click)
            }
            XCTAssertTrue(waitForSearchFocus(true), "Clicking the padding must focus Profile search")
        } else if case .failed = vm.profileStatus {
            let message = try XCTUnwrap(scrollViews.first { controlFrame($0, in: view).maxY <= searchFrame.minY })
            XCTAssertLessThanOrEqual(message.bounds.height, 132)
            XCTAssertGreaterThan(try XCTUnwrap(message.documentView).bounds.height, message.contentSize.height)
        }
        XCTAssertGreaterThanOrEqual(controls.count, vm.selectedSession == nil ? 3 : 4,
                                    "Reload, the profile source, optional SSO login and profile search must remain available")
        for frame in controls {
            XCTAssertGreaterThanOrEqual(frame.minX, 0)
            XCTAssertLessThanOrEqual(frame.maxX, size.width)
            XCTAssertGreaterThanOrEqual(frame.minY, 0)
            XCTAssertLessThanOrEqual(frame.maxY, size.height)
        }
    }

    private func render(_ vm: ProfileViewModel, language: String, scheme: ColorScheme, width: Double, showsRegion: Bool) throws {
        let root = ProfileBarView(vm: vm, onRetry: { XCTFail("Layout must not retry a connection") },
                                  onLogin: { XCTFail("Layout must not start login") },
                                  onCancelLogin: { XCTFail("Layout must not cancel login") }, showsResourceRegion: showsRegion,
                                  onQuickJump: { XCTFail("Layout must not open Quick Jump") }, identityPresented: .constant(false))
            .frame(width: width, height: 66, alignment: .topLeading)
            .environment(\.locale, Locale(identifier: language)).environment(\.colorScheme, scheme)
            .background(Color(nsColor: .windowBackgroundColor))
        let view = NSHostingView(rootView: root)
        let window = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: width, height: 66),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.orderBack(nil)
        defer { window.close() }
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        view.layoutSubtreeIfNeeded()
        let context = "\(language)-\(scheme == .dark ? "dark" : "light")-\(Int(width))-\(showsRegion ? "regional" : "global")-\(vm.selectedSession == nil ? "other" : "sso")-\(vm.selectedProfileID == nil ? "empty" : "selected")"
        var frames = controlFrames(in: view)
        XCTAssertGreaterThanOrEqual(frames.count, 3, context)
        // A borderless Menu is backed by a native button, not a SwiftUI focus ring.
        let menuButtons = descendants(view).compactMap { $0 as? NSButton }.filter { !$0.isHiddenOrHasHiddenAncestor }
        let regionButton = menuButtons.first { $0.title.contains(vm.selectedRegion) }
        if showsRegion, let regional = regionButton {
            let label = AWSRegionCatalog.displayName(for: vm.selectedRegion, locale: Locale(identifier: language))
            XCTAssertTrue(regional.title.contains(label), "Region control must show location and region code: \(context)")
            XCTAssertGreaterThanOrEqual(regional.bounds.width + 1, regional.intrinsicContentSize.width,
                                        "Keep the full region code visible: \(context)")
            XCTAssertEqual(regional.isEnabled, vm.selectedProfile != nil && !vm.isSigningIn, context)
            frames.append(controlFrame(regional, in: view))
        } else if showsRegion {
            let types = Set(descendants(view).map { String(describing: type(of: $0)) })
            XCTFail("Missing region control in \(context) · \(menuButtons.map(\.title)) · \(types)")
        } else {
            XCTAssertNil(regionButton, "Global services must not expose a resource region selector")
        }
        frames.sort { $0.minX < $1.minX }
        let quickJump = try XCTUnwrap(frames.first, context)
        let appearance = try XCTUnwrap(frames.last, context)
        XCTAssertGreaterThanOrEqual(quickJump.minX, 180, "Title bar must leave room for native window controls and title")
        XCTAssertGreaterThanOrEqual(quickJump.width, 142)
        XCTAssertGreaterThan(appearance.maxX, width - 26, "Appearance belongs at the trailing edge")
        for (previous, next) in zip(frames, frames.dropFirst()) {
            XCTAssertLessThanOrEqual(previous.maxX, next.minX, "Title bar controls must not overlap: \(context)")
        }
        for frame in frames {
            XCTAssertGreaterThanOrEqual(frame.minX, 0)
            XCTAssertLessThanOrEqual(frame.maxX, width)
            XCTAssertGreaterThanOrEqual(frame.minY, 0)
            XCTAssertLessThanOrEqual(frame.maxY, 66, context)
            XCTAssertEqual(frame.midY, 33, accuracy: 3, "All title bar controls must share one row: \(context)")
        }
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".tmp/native-layout-redesign/profile-header", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let selection = vm.selectedProfileID == nil ? "empty" : "selected"
        let status: String
        switch vm.profileStatus {
        case .idle: status = "idle"
        case .checking: status = "checking"
        case .valid: status = "verified"
        case .failed: status = "failed"
        }
        try png.write(to: output.appendingPathComponent("\(language)-\(scheme == .dark ? "dark" : "light")-\(Int(width))-\(showsRegion ? "regional" : "global")-\(selection)-\(status).png"))
    }

    private func controlFrames(in view: NSView) -> [NSRect] {
        descendants(view).filter {
            NSStringFromClass(type(of: $0)).hasSuffix("_FocusRingView")
                && !$0.isHiddenOrHasHiddenAncestor && $0.bounds.width > 0 && $0.bounds.height > 0
        }.map { controlFrame($0, in: view) }
    }

    private func controlFrame(_ control: NSView, in view: NSView) -> NSRect {
        let frame = control.convert(control.bounds, to: view)
        return view.isFlipped ? frame : NSRect(x: frame.minX, y: view.bounds.maxY - frame.maxY,
                                              width: frame.width, height: frame.height)
    }

    private func descendants(_ view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants($0) }
    }

}
