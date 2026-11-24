import Foundation

enum QuickJumpSection: Int, CaseIterable, Identifiable {
    case loadedResources
    case savedResources
    case services
    case idLookup

    var id: Self { self }

    var title: String {
        switch self {
        case .loadedResources: return "Loaded Resources"
        case .savedResources: return "Favorites & Recent"
        case .services: return "Services & Workspace"
        case .idLookup: return "ID & ARN Lookup"
        }
    }
}

enum QuickJumpAction: Equatable {
    case selectLoadedResource(service: AWSService, resourceID: String)
    case openFavorite(ResourceFavorite)
    case openRecent(ResourceFavorite)
    case openService(AWSService)
    case openWorkspace(WorkspaceDestination)
    case searchInService(service: AWSService, query: String)
}

struct QuickJumpItem: Identifiable, Equatable {
    let id: String
    let section: QuickJumpSection
    let title: String
    let subtitle: String
    let badge: String
    let systemImage: String
    let searchTokens: [String]
    let action: QuickJumpAction

    init(
        id: String,
        section: QuickJumpSection,
        title: String,
        subtitle: String,
        badge: String,
        systemImage: String,
        searchTokens: [String] = [],
        action: QuickJumpAction
    ) {
        self.id = id
        self.section = section
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.systemImage = systemImage
        self.searchTokens = searchTokens
        self.action = action
    }
}

enum QuickJumpMatcher {
    static func filter(
        items: [QuickJumpItem],
        query: String,
        isProfileReady: Bool,
        currentRegion: String?,
        locale: Locale = .current
    ) -> [QuickJumpItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let tokens = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let deduplicated = deduplicateSavedItems(items, currentRegion: currentRegion)

        var matched: [(item: QuickJumpItem, score: Int)] = []
        if tokens.isEmpty {
            matched = deduplicated.map { ($0, 0) }
        } else {
            for item in deduplicated {
                guard let score = matchScore(item: item, fullQuery: trimmed, tokens: tokens) else { continue }
                matched.append((item, score))
            }
        }

        matched.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            if lhs.item.section.rawValue != rhs.item.section.rawValue {
                return lhs.item.section.rawValue < rhs.item.section.rawValue
            }
            return lhs.item.title.localizedCaseInsensitiveCompare(rhs.item.title) == .orderedAscending
        }

        var results = matched.map(\.item)
        if !trimmed.isEmpty, isProfileReady {
            let hasExactLoadedHit = matched.contains {
                $0.item.section == .loadedResources && $0.score >= 300
            }
            if !hasExactLoadedHit {
                results.append(contentsOf: inferLookupItems(for: trimmed, locale: locale))
            }
        }
        return results
    }

    static func inferLookupItems(for query: String, locale: Locale = .current) -> [QuickJumpItem] {
        let candidate = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty, !candidate.contains(where: { $0.isWhitespace || $0.isNewline }) else {
            return []
        }

        var targets: [AWSService] = []
        let lowered = candidate.lowercased()

        if lowered.range(of: "^i-(?:[0-9a-f]{8}|[0-9a-f]{17})\\z", options: .regularExpression) != nil {
            targets = [.ec2]
        } else if lowered.range(of: "^sg-(?:[0-9a-f]{8}|[0-9a-f]{17})\\z", options: .regularExpression) != nil {
            targets = [.securityGroups]
        } else if lowered.range(of: "^vol-(?:[0-9a-f]{8}|[0-9a-f]{17})\\z", options: .regularExpression) != nil {
            targets = [.ebsVolumes]
        } else if lowered.range(of: "^snap-(?:[0-9a-f]{8}|[0-9a-f]{17})\\z", options: .regularExpression) != nil {
            targets = [.ebsSnapshots]
        } else if lowered.range(of: "^(?:\\d{1,3}\\.){3}\\d{1,3}\\z", options: .regularExpression) != nil {
            let octets = lowered.split(separator: ".").compactMap { Int($0) }
            if octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) {
                targets = [.ec2]
            }
        } else if lowered.hasPrefix("arn:aws") {
            let parts = lowered.split(separator: ":", maxSplits: 5, omittingEmptySubsequences: false)
            if parts.count >= 6 {
                switch parts[2] {
                case "lambda": targets = [.lambda]
                case "sns": targets = [.sns]
                case "rds": targets = [.rds]
                case "cloudwatch": targets = [.alarms]
                case "logs": targets = [.logs]
                case "autoscaling": targets = [.autoScaling]
                case "codecommit": targets = [.codeCommit]
                case "elasticloadbalancing":
                    if parts[5].hasPrefix("targetgroup/") {
                        targets = [.targetGroups]
                    } else if parts[5].hasPrefix("loadbalancer/") {
                        targets = [.loadBalancers]
                    }
                default: break
                }
            }
        }

        return targets.map { service in
            let serviceTitle = service.displayTitle(locale: locale)
            return QuickJumpItem(
                id: "lookup.\(service.rawValue).\(candidate)",
                section: .idLookup,
                title: L10n.format("Switch to %@ and search %@", serviceTitle, candidate, locale: locale),
                subtitle: L10n.text("Open this service and filter by the entered ID, IP, or ARN.", locale: locale),
                badge: serviceTitle,
                systemImage: service.icon,
                action: .searchInService(service: service, query: candidate)
            )
        }
    }

    private static func deduplicateSavedItems(_ items: [QuickJumpItem], currentRegion: String?) -> [QuickJumpItem] {
        var loadedKeys: Set<String> = []
        for item in items where item.section == .loadedResources {
            if case .selectLoadedResource(let service, let resourceID) = item.action {
                let regionKey = service == .route53 ? "global" : (currentRegion ?? "")
                loadedKeys.insert("\(service.rawValue)|\(regionKey)|\(resourceID)")
            }
        }

        var seenSavedKeys: Set<String> = []
        var filtered: [QuickJumpItem] = []
        for item in items {
            switch item.action {
            case .openFavorite(let resource), .openRecent(let resource):
                let key = "\(resource.service.rawValue)|\(resource.region)|\(resource.resourceID)"
                if loadedKeys.contains(key) || !seenSavedKeys.insert(key).inserted {
                    continue
                }
                filtered.append(item)
            default:
                filtered.append(item)
            }
        }
        return filtered
    }

    private static func matchScore(item: QuickJumpItem, fullQuery: String, tokens: [String]) -> Int? {
        let primaryFields = [item.title, item.subtitle] + item.searchTokens
        let searchableFields = primaryFields + [item.badge]
        for token in tokens {
            guard searchableFields.contains(where: { $0.localizedCaseInsensitiveContains(token) }) else {
                return nil
            }
        }

        let loweredQuery = fullQuery.lowercased()
        let loweredFields = primaryFields.map { $0.lowercased() }.filter { !$0.isEmpty }
        var score = 0
        if loweredFields.contains(loweredQuery) {
            score = 300
        } else if loweredFields.contains(where: { $0.hasPrefix(loweredQuery) }) {
            score = 200
        } else if loweredFields.contains(where: { $0.contains(loweredQuery) }) {
            score = 120
        } else {
            score = 60
        }
        return score
    }
}
