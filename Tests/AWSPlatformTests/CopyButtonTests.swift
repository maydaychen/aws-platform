import AppKit
import SwiftUI
import Vision
import XCTest
@testable import AWSPlatform

@MainActor
final class CopyButtonTests: XCTestCase {
    func testCopyFeedbackStateSuccessWritesPasteboardAndAutoResets() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }

        let state = CopyFeedbackState()
        XCTAssertFalse(state.isCopied)

        let didCopy = state.copy("i-0123456789abcdef0", feedbackDurationNanoseconds: 60_000_000) {
            CopyFeedbackState.copyToPasteboard($0, pasteboard: pasteboard)
        }
        XCTAssertTrue(didCopy)
        XCTAssertTrue(state.isCopied)
        XCTAssertEqual(pasteboard.string(forType: .string), "i-0123456789abcdef0")

        try await until { !state.isCopied }
        XCTAssertFalse(state.isCopied)
    }

    func testCopyFeedbackStateFailureLeavesOrResetsToIdle() {
        let state = CopyFeedbackState()
        XCTAssertFalse(state.copy("i-fail", feedbackDurationNanoseconds: 5_000_000_000) { _ in false })
        XCTAssertFalse(state.isCopied)

        XCTAssertTrue(state.copy("i-ok", feedbackDurationNanoseconds: 5_000_000_000) { _ in true })
        XCTAssertTrue(state.isCopied)

        XCTAssertFalse(state.copy("i-fail-after", feedbackDurationNanoseconds: 5_000_000_000) { _ in false })
        XCTAssertFalse(state.isCopied)
    }

    func testCopyFeedbackStateRapidRecopyCancelsEarlierResetAndResetClearsState() async throws {
        let state = CopyFeedbackState()
        XCTAssertTrue(state.copy("first", feedbackDurationNanoseconds: 80_000_000) { _ in true })
        try await Task.sleep(nanoseconds: 35_000_000)

        XCTAssertTrue(state.copy("second", feedbackDurationNanoseconds: 250_000_000) { _ in true })
        try await Task.sleep(nanoseconds: 90_000_000)
        XCTAssertTrue(state.isCopied, "A second copy must cancel the earlier auto-reset task")

        state.reset()
        XCTAssertFalse(state.isCopied)
    }

    func testCopiedLocalizationProvidesEnglishAndSimplifiedChineseText() {
        XCTAssertEqual(L10n.text("Copied", locale: Locale(identifier: "en")), "Copied")
        XCTAssertEqual(L10n.text("Copied", locale: Locale(identifier: "zh-Hans")), "已复制")
    }

    func testEC2DetailHeaderCopyButtonUpdatesPasteboardShowsCopiedLabelAndAutoResets() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }

        let instance = Self.sampleInstance(id: "i-copy-feedback-en")
        let view = EC2DetailHeaderView(
            instance: instance,
            scope: nil,
            isCurrentSelection: true,
            isFavorite: false,
            canToggleFavorite: true,
            onToggleFavorite: {},
            onShowRelationships: {},
            copyFeedbackDurationNanoseconds: 150_000_000
        ) { value in
            CopyFeedbackState.copyToPasteboard(value, pasteboard: pasteboard)
        }
        .padding()

        let mounted = mount(view, width: 480, height: 360, language: "en")
        defer { mounted.window.close() }
        await settle()

        let initialText = try renderedStrings(mounted, languages: ["en-US"])
        XCTAssertFalse(initialText.contains { $0.contains("Copied") })

        let buttons = focusRingButtons(in: mounted.view)
        XCTAssertEqual(buttons.count, 4)
        guard buttons.count == 4 else { return }

        try click(buttons[1], in: mounted)
        try await until { pasteboard.string(forType: .string) == instance.instanceId }
        await settle()

        let copiedText = try renderedStrings(mounted, languages: ["en-US"])
        XCTAssertTrue(copiedText.contains { $0.contains("Copied") }, "Expected visible 'Copied' feedback, got: \(copiedText)")

        try await until {
            let text = (try? self.renderedStrings(mounted, languages: ["en-US"])) ?? []
            return !text.contains { $0.contains("Copied") }
        }
    }

    func testEC2DetailHeaderCopyButtonChineseFeedbackPreservedAcrossResizeAndResetOnChange() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }

        let hostModel = HeaderHostModel(
            instance: Self.sampleInstance(id: "i-first-instance"),
            width: 860
        )
        let wrapper = EC2HeaderTestWrapper(
            model: hostModel,
            copyFeedbackDurationNanoseconds: 5_000_000_000
        ) { value in
            CopyFeedbackState.copyToPasteboard(value, pasteboard: pasteboard)
        }

        let mounted = mount(wrapper, width: 900, height: 360, language: "zh-Hans")
        defer { mounted.window.close() }
        await settle()

        let initialText = try renderedStrings(mounted, languages: ["zh-Hans", "en-US"])
        XCTAssertFalse(initialText.contains { $0.contains("已复制") })

        let wideButtons = focusRingButtons(in: mounted.view)
        XCTAssertEqual(wideButtons.count, 4)
        guard wideButtons.count == 4 else { return }
        try click(wideButtons[1], in: mounted)

        try await until { pasteboard.string(forType: .string) == "i-first-instance" }
        await settle()
        let copiedWideText = try renderedStrings(mounted, languages: ["zh-Hans", "en-US"])
        XCTAssertTrue(copiedWideText.contains { $0.contains("已复制") },
                      "Expected localized '已复制' feedback, got: \(copiedWideText)")

        hostModel.width = 480
        await settle()
        let copiedNarrowText = try renderedStrings(mounted, languages: ["zh-Hans", "en-US"])
        XCTAssertTrue(copiedNarrowText.contains { $0.contains("已复制") },
                      "ViewThatFits layout switch must preserve active copy feedback, got: \(copiedNarrowText)")

        hostModel.instance = Self.sampleInstance(id: "i-second-instance")
        await settle()
        try await until {
            let text = (try? self.renderedStrings(mounted, languages: ["zh-Hans", "en-US"])) ?? []
            return text.contains { $0.contains("i-second-instance") } && !text.contains { $0.contains("已复制") }
        }
    }

    @MainActor
    private final class HeaderHostModel: ObservableObject {
        @Published var instance: EC2InstanceModel
        @Published var width: CGFloat

        init(instance: EC2InstanceModel, width: CGFloat) {
            self.instance = instance
            self.width = width
        }
    }

    private struct EC2HeaderTestWrapper: View {
        @ObservedObject var model: HeaderHostModel
        let copyFeedbackDurationNanoseconds: UInt64
        let copyAction: (String) -> Bool

        var body: some View {
            EC2DetailHeaderView(
                instance: model.instance,
                scope: nil,
                isCurrentSelection: true,
                isFavorite: false,
                canToggleFavorite: true,
                onToggleFavorite: {},
                onShowRelationships: {},
                copyFeedbackDurationNanoseconds: copyFeedbackDurationNanoseconds,
                copyAction: copyAction
            )
            .padding()
            .frame(width: model.width, alignment: .leading)
        }
    }

    private struct Mounted {
        let view: NSHostingView<AnyView>
        let window: NSWindow
    }

    private func mount<Content: View>(
        _ content: Content,
        width: CGFloat,
        height: CGFloat,
        language: String
    ) -> Mounted {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let root = content
            .frame(width: width, height: height, alignment: .topLeading)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.locale, Locale(identifier: language))
        let view = NSHostingView(rootView: AnyView(root))
        let window = NSWindow(
            contentRect: NSRect(x: -10_000, y: -10_000, width: width, height: height),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.appearance = NSAppearance(named: .aqua)
        window.orderBack(nil)
        return Mounted(view: view, window: window)
    }

    private func renderedStrings(_ mounted: Mounted, languages: [String]) throws -> [String] {
        let appearance = try XCTUnwrap(mounted.window.appearance)
        appearance.performAsCurrentDrawingAppearance {
            mounted.view.layoutSubtreeIfNeeded()
            mounted.window.displayIfNeeded()
            mounted.view.displayIfNeeded()
        }
        let bitmap = try XCTUnwrap(mounted.view.bitmapImageRepForCachingDisplay(in: mounted.view.bounds))
        appearance.performAsCurrentDrawingAppearance {
            mounted.view.cacheDisplay(in: mounted.view.bounds, to: bitmap)
        }
        let image = try XCTUnwrap(bitmap.cgImage)
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = languages
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    }

    private func focusRingButtons(in root: NSView) -> [NSView] {
        descendants(root)
            .filter { String(describing: type(of: $0)) == "_FocusRingView" && !$0.isHiddenOrHasHiddenAncestor }
            .sorted {
                let first = $0.convert($0.bounds, to: root)
                let second = $1.convert($1.bounds, to: root)
                if abs(first.midY - second.midY) > 1 {
                    return root.isFlipped ? first.midY < second.midY : first.midY > second.midY
                }
                return first.minX < second.minX
            }
    }

    private func descendants(_ view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants($0) }
    }

    private func click(_ view: NSView, in mounted: Mounted) throws {
        let point = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
        let down = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: point,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: mounted.window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        ))
        let up = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseUp,
            location: point,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime + 0.001,
            windowNumber: mounted.window.windowNumber,
            context: nil,
            eventNumber: 1,
            clickCount: 1,
            pressure: 0
        ))
        NSApplication.shared.postEvent(up, atStart: true)
        mounted.window.sendEvent(down)
        mounted.window.sendEvent(up)
    }

    private func settle() async {
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(15))
        }
    }

    private func until(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<250 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTFail("Timed out waiting for expected copy feedback state")
    }

    private static func sampleInstance(id: String) -> EC2InstanceModel {
        EC2InstanceModel(
            instanceId: id,
            name: "api-server-01",
            instanceType: "t3.large",
            state: "running",
            privateIP: "10.0.12.84",
            publicIP: nil,
            platformDetails: "Linux / UNIX",
            architecture: "x86_64",
            vpcId: "vpc-0123456789abcdef0",
            subnetId: nil,
            availabilityZone: "eu-central-1a",
            securityGroups: [],
            imageId: nil,
            imageName: nil,
            keyName: nil,
            launchTime: nil,
            tags: [:]
        )
    }
}
