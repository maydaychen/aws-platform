import AppKit
import SwiftUI
import XCTest
@testable import AWSPlatform

@MainActor
final class WorkspaceBrowserPresentationTests: XCTestCase {
    func testTwoPaneWorkspacePreservesScopeWhileChangingAppearanceAndSize() async throws {
        let suite = "WorkspaceBrowser.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let identity = AWSIdentity(account: "111122223333", arn: "arn:aws:iam::111122223333:role/Reader",
                                   userID: "offline-preview")
        var validations = 0
        let profiles = ProfileViewModel(defaults: defaults, profileValidator: { _, _ in
            validations += 1
            return identity
        })
        let profile = AWSProfile(name: "prod-readonly", region: "ap-northeast-1", ssoStartURL: nil,
                                 ssoRegion: nil, ssoAccountID: nil, ssoRoleName: nil)
        profiles.loadProfiles([profile])
        profiles.selectSource(.other)
        profiles.selectProfile(id: profile.id)
        let verified = await profiles.configureProvider()
        XCTAssertTrue(verified)
        let scope = MonitoringScope(profile: profile, identity: identity, region: profile.region)
        let vm = EC2ViewModel(detailLoader: { EC2SecurityRulesFixture.detail($0) }, sectionLoader: { _, _ in
            XCTFail("Appearance changes must not prefetch other sections")
            throw HealthError.invalidScope
        }, scope: scope)
        let names = ["web-prod-01", "web-prod-02", "api-gateway", "worker-01", "worker-02",
                     "bastion", "redis-cache", "staging-api"]
        vm.instances = names.enumerated().map { index, name in
            EC2InstanceModel(instanceId: "i-0ac48e21b37fd52e\(index)", name: name,
                             instanceType: "t3.large", state: [4, 7].contains(index) ? "stopped" : "running",
                             privateIP: "10.0.1.\(23 + index)", publicIP: "198.51.100.24", platformDetails: "Linux / UNIX",
                             architecture: "x86_64", vpcId: "vpc-0123456789abcdef0", subnetId: "subnet-0a1b2c3d4e5f60718",
                             availabilityZone: "ap-northeast-1a", securityGroups: ["sg-example"],
                             imageId: "ami-0b74f6f1234567890", imageName: nil, keyName: "prod-key",
                             launchTime: Date(timeIntervalSince1970: 1_770_000_000), tags: ["Name": name, "Stage": "prod"])
        }
        let instance = vm.instances[1]
        vm.selectedInstance = instance
        await vm.waitForCurrentDetail()
        let metrics = ResourceMetricsViewModel { _, _, _ in
            XCTFail("Metrics require an explicit query")
            throw HealthError.invalidScope
        }
        let groups = EC2TargetGroupsViewModel { _, _ in
            XCTFail("Target groups require an explicit query")
            throw HealthError.invalidScope
        }
        for (width, height, language, scheme) in [(1100, 760, "zh-Hans", ColorScheme.dark), (1000, 600, "en", .light),
                                                   (1100, 760, "zh-Hans", .light)] {
            let size = NSSize(width: width, height: height)
            let root = VStack(spacing: 0) {
                ProfileBarView(vm: profiles, onRetry: { XCTFail() }, identityPresented: .constant(false))
                WorkspaceTheme.border.frame(height: 1)
                WorkspaceBrowser(selectedService: .constant(.ec2), destination: .constant(.resources),
                                 ec2: vm, isNavigating: false) {
                    EC2ListView(vm: vm)
                } detail: {
                    EC2DetailView(instance: instance, vm: vm, monitoringScope: scope, metricsVM: metrics,
                                  membershipsVM: groups, onToggleFavorite: {}, onShowRelationships: {}, onOpenConsole: {})
                }
            }
            .frame(width: size.width, height: size.height)
            .background(WorkspaceTheme.paper)
            .environment(\.locale, Locale(identifier: language))
            .environment(\.colorScheme, scheme)
            let host = NSHostingView(rootView: root)
            let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -10000, y: -10000), size: size),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            window.contentView = host
            window.orderBack(nil)
            defer { window.close() }
            try await Task.sleep(for: .milliseconds(180))
            host.layoutSubtreeIfNeeded()
            let split = try XCTUnwrap(splitView(in: host))
            XCTAssertEqual(split.arrangedSubviews.count, 2)
            XCTAssertGreaterThanOrEqual(split.arrangedSubviews[0].frame.width, 280)
            XCTAssertGreaterThanOrEqual(split.arrangedSubviews[1].frame.width, WorkspaceLayout.summaryWideMinimum)
            XCTAssertEqual(split.frame.height, size.height - 67, accuracy: 1)
            XCTAssertEqual(vm.selectedInstance, instance)
            XCTAssertEqual(vm.scope, scope)
            XCTAssertTrue(profiles.isProfileReady)
            if let directory = ProcessInfo.processInfo.environment["AWS_PLATFORM_WORKSPACE_CAPTURES"] {
                let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: bitmap)
                let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                let name = "workspace-\(language)-\(scheme == .dark ? "dark" : "light").png"
                try data.write(to: URL(fileURLWithPath: directory).appendingPathComponent(name))
            }
        }
        XCTAssertEqual(validations, 1)
        await profiles.shutdown()
    }

    private func splitView(in view: NSView) -> NSSplitView? {
        if let split = view as? NSSplitView { return split }
        for child in view.subviews {
            if let split = splitView(in: child) { return split }
        }
        return nil
    }
}
