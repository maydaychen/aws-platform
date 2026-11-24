import XCTest
@testable import AWSPlatform

final class QuickJumpTests: XCTestCase {
    func testFilterRanksExactMatchBeforePrefixAndDeduplicatesSavedItems() {
        let favSameAsLoaded = ResourceFavorite(
            profileName: "prod",
            accountID: "123456789012",
            region: "ap-northeast-1",
            service: .ec2,
            resourceID: "i-0abc1234",
            displayName: "web-api-01"
        )
        let favDifferentRegion = ResourceFavorite(
            profileName: "prod",
            accountID: "123456789012",
            region: "us-west-2",
            service: .ec2,
            resourceID: "i-0abc1234",
            displayName: "web-api-01"
        )
        let items = [
            QuickJumpItem(
                id: "svc.ec2",
                section: .services,
                title: "EC2",
                subtitle: "",
                badge: "Service",
                systemImage: "server.rack",
                searchTokens: ["EC2"],
                action: .openService(.ec2)
            ),
            QuickJumpItem(
                id: "loaded.ec2.prefix",
                section: .loadedResources,
                title: "web-api-01-canary",
                subtitle: "i-0def5678 · 10.0.1.20",
                badge: "EC2",
                systemImage: "server.rack",
                searchTokens: ["i-0def5678", "10.0.1.20"],
                action: .selectLoadedResource(service: .ec2, resourceID: "i-0def5678")
            ),
            QuickJumpItem(
                id: "loaded.ec2.exact",
                section: .loadedResources,
                title: "web-api-01",
                subtitle: "i-0abc1234 · 10.0.1.10",
                badge: "EC2",
                systemImage: "server.rack",
                searchTokens: ["i-0abc1234", "10.0.1.10"],
                action: .selectLoadedResource(service: .ec2, resourceID: "i-0abc1234")
            ),
            QuickJumpItem(
                id: "fav.dup",
                section: .savedResources,
                title: "web-api-01",
                subtitle: "i-0abc1234 · ap-northeast-1",
                badge: "EC2 · Favorite",
                systemImage: "star.fill",
                searchTokens: ["i-0abc1234", "ap-northeast-1"],
                action: .openFavorite(favSameAsLoaded)
            ),
            QuickJumpItem(
                id: "recent.dup",
                section: .savedResources,
                title: "web-api-01",
                subtitle: "i-0abc1234 · us-west-2",
                badge: "EC2 · Recent",
                systemImage: "clock.arrow.circlepath",
                searchTokens: ["i-0abc1234", "us-west-2"],
                action: .openFavorite(favDifferentRegion)
            ),
            QuickJumpItem(
                id: "recent.dup2",
                section: .savedResources,
                title: "web-api-01",
                subtitle: "i-0abc1234 · us-west-2",
                badge: "EC2 · Recent",
                systemImage: "clock.arrow.circlepath",
                searchTokens: ["i-0abc1234", "us-west-2"],
                action: .openRecent(favDifferentRegion)
            ),
        ]

        let filtered = QuickJumpMatcher.filter(
            items: items,
            query: "web-api-01",
            isProfileReady: true,
            currentRegion: "ap-northeast-1"
        )
        // fav.dup (same region as loaded) removed; recent.dup2 (duplicate saved key in us-west-2) removed.
        XCTAssertEqual(filtered.map(\.id), ["loaded.ec2.exact", "recent.dup", "loaded.ec2.prefix"])

        // Multi-token match across title and IP searchToken
        let ipMatch = QuickJumpMatcher.filter(
            items: items,
            query: "canary 10.0.1.20",
            isProfileReady: true,
            currentRegion: "ap-northeast-1"
        )
        XCTAssertEqual(ipMatch.map(\.id), ["loaded.ec2.prefix"])
    }

    func testInfersTargetServiceFromIDsAndARNsOnlyWhenReadyAndUnloaded() {
        let locale = Locale(identifier: "en")
        let cases: [(String, AWSService)] = [
            ("i-0123456789abcdef0", .ec2),
            ("sg-01234567", .securityGroups),
            ("vol-0123456789abcdef0", .ebsVolumes),
            ("snap-0123456789abcdef0", .ebsSnapshots),
            ("10.0.12.84", .ec2),
            ("arn:aws:lambda:us-east-1:123456789012:function:orders", .lambda),
            ("arn:aws:sns:us-east-1:123456789012:alerts", .sns),
            ("arn:aws:rds:us-east-1:123456789012:db:orders", .rds),
            ("arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/api/1", .loadBalancers),
            ("arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/api/2", .targetGroups),
        ]

        for (query, expectedService) in cases {
            let results = QuickJumpMatcher.filter(
                items: [],
                query: query,
                isProfileReady: true,
                currentRegion: "us-east-1",
                locale: locale
            )
            XCTAssertEqual(results.count, 1, "Expected lookup item for \(query)")
            XCTAssertEqual(results.first?.action, .searchInService(service: expectedService, query: query))

            // Must stay disabled when profile is not verified
            let unverified = QuickJumpMatcher.filter(
                items: [],
                query: query,
                isProfileReady: false,
                currentRegion: nil,
                locale: locale
            )
            XCTAssertTrue(unverified.isEmpty, "Lookup item must not appear before profile verification")
        }

        // Invalid IPv4 octet (>255) must not infer EC2
        XCTAssertTrue(QuickJumpMatcher.inferLookupItems(for: "999.0.0.1", locale: locale).isEmpty)

        // Exact loaded EC2 ID must suppress redundant lookup row
        let loaded = [
            QuickJumpItem(
                id: "loaded.ec2.i-12345678",
                section: .loadedResources,
                title: "api-01",
                subtitle: "i-12345678",
                badge: "EC2",
                systemImage: "server.rack",
                searchTokens: ["i-12345678"],
                action: .selectLoadedResource(service: .ec2, resourceID: "i-12345678")
            )
        ]
        let hits = QuickJumpMatcher.filter(
            items: loaded,
            query: "i-12345678",
            isProfileReady: true,
            currentRegion: "us-east-1",
            locale: locale
        )
        XCTAssertEqual(hits.map(\.id), ["loaded.ec2.i-12345678"])
    }
}
