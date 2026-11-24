import SwiftUI

extension ContentView {
    var quickJumpScopeSummary: String? {
        guard let profile = profileVM.selectedProfile,
              case .valid(let identity) = profileVM.profileStatus else { return nil }
        let regionText = AWSRegionCatalog.displayName(for: profileVM.selectedRegion, locale: locale)
        return "\(profile.name) · \(identity.account) · \(regionText)"
    }

    var quickJumpSheet: some View {
        QuickJumpView(
            items: quickJumpItems,
            isProfileReady: profileVM.isProfileReady && currentMonitoringScope != nil,
            scopeSummary: quickJumpScopeSummary,
            currentRegion: profileVM.isProfileReady ? profileVM.selectedRegion : nil,
            onSelect: performQuickJump
        )
    }

    var quickJumpItems: [QuickJumpItem] {
        var result: [QuickJumpItem] = []

        if profileVM.isProfileReady, let scope = currentMonitoringScope {
            result.append(contentsOf: loadedQuickJumpItems(scope: scope))
        }

        if let recentScope = currentRecentScope {
            let scopedFavorites = favoritesVM.favorites.filter {
                $0.profileName == recentScope.profileName && $0.accountID == recentScope.accountID
            }
            for fav in scopedFavorites {
                let svc = fav.service.displayTitle(locale: locale)
                result.append(QuickJumpItem(
                    id: "favorite.\(fav.profileName).\(fav.region).\(fav.service.rawValue).\(fav.resourceID)",
                    section: .savedResources,
                    title: fav.displayName,
                    subtitle: "\(fav.resourceID) · \(fav.region)",
                    badge: "\(svc) · \(L10n.text("Favorite", locale: locale))",
                    systemImage: "star.fill",
                    searchTokens: [fav.resourceID, fav.region, fav.service.rawValue, svc],
                    action: .openFavorite(fav)
                ))
            }

            for entry in recentsVM.entries(for: recentScope) {
                let res = entry.resource
                let svc = res.service.displayTitle(locale: locale)
                result.append(QuickJumpItem(
                    id: "recent.\(res.profileName).\(res.region).\(res.service.rawValue).\(res.resourceID)",
                    section: .savedResources,
                    title: res.displayName,
                    subtitle: "\(res.resourceID) · \(res.region)",
                    badge: "\(svc) · \(L10n.text("Recent", locale: locale))",
                    systemImage: "clock.arrow.circlepath",
                    searchTokens: [res.resourceID, res.region, res.service.rawValue, svc],
                    action: .openRecent(res)
                ))
            }
        }

        let workspaceItems: [(WorkspaceDestination, String, String, String)] = [
            (.favorites, "Favorites", "star", "favorites"),
            (.recents, "Recent", "clock.arrow.circlepath", "recents"),
            (.costs, "Costs", "chart.bar.xaxis", "costs billing"),
            (.health, "Health", "heart.text.square", "health events"),
        ]
        for (dest, titleKey, icon, keyword) in workspaceItems {
            result.append(QuickJumpItem(
                id: "workspace.\(titleKey)",
                section: .services,
                title: L10n.text(titleKey, locale: locale),
                subtitle: "",
                badge: L10n.text("Workspace", locale: locale),
                systemImage: icon,
                searchTokens: [titleKey, keyword],
                action: .openWorkspace(dest)
            ))
        }

        for service in AWSService.allCases {
            let localized = service.displayTitle(locale: locale)
            result.append(QuickJumpItem(
                id: "service.\(service.rawValue)",
                section: .services,
                title: localized,
                subtitle: service.rawValue == localized ? "" : service.rawValue,
                badge: L10n.text("Service", locale: locale),
                systemImage: service.icon,
                searchTokens: [service.rawValue, service.sidebarTitle, localized],
                action: .openService(service)
            ))
        }

        return result
    }

    func performQuickJump(_ action: QuickJumpAction) {
        closeRelationships()
        relatedNavigation.cancel()
        elbNavigation.cancel()
        favoriteNavigation.cancel()

        switch action {
        case .openWorkspace(let nextDestination):
            destination = nextDestination
        case .openService(let service):
            selectedService = service
            destination = .resources
        case .openFavorite(let resource):
            openSavedResource(resource, source: .favorite)
        case .openRecent(let resource):
            openSavedResource(resource, source: .recent)
        case .selectLoadedResource(let service, let resourceID):
            selectLoadedQuickJumpResource(service: service, resourceID: resourceID)
        case .searchInService(let service, let query):
            applyQuickJumpSearch(service: service, query: query)
        }
    }

    private func selectLoadedQuickJumpResource(service: AWSService, resourceID: String) {
        if service == .s3, s3BrowsingBucket != nil {
            s3TransferVM.leaveBrowser()
            s3VM.leaveObjectBrowser()
            s3BrowsingBucket = nil
        }
        selectedService = service
        destination = .resources

        switch service {
        case .ec2:
            if let item = ec2VM.instances.first(where: { $0.instanceId == resourceID }) {
                ec2VM.selectedInstance = item
            }
        case .autoScaling:
            if let group = autoScalingVM.groups.first(where: { $0.arn == resourceID }) {
                autoScalingVM.selectedGroup = group
            }
        case .ebsVolumes:
            if let vol = volumesVM.resources.first(where: { $0.id == resourceID }) {
                volumesVM.selectedResource = vol
            }
        case .ebsSnapshots:
            if let snap = snapshotsVM.resources.first(where: { $0.id == resourceID }) {
                snapshotsVM.selectedResource = snap
            }
        case .loadBalancers:
            if let lb = elbVM.loadBalancers.first(where: { $0.arn == resourceID }) {
                elbVM.selectedLoadBalancer = lb
            }
        case .targetGroups:
            if let tg = elbVM.targetGroups.first(where: { $0.arn == resourceID }) {
                elbVM.selectedTargetGroup = tg
            }
        case .securityGroups:
            if let sg = securityGroupsVM.groups.first(where: { $0.id == resourceID }) {
                securityGroupsVM.selectedGroup = sg
            }
        case .lambda:
            if let fn = lambdaVM.functions.first(where: { $0.functionName == resourceID }) {
                lambdaVM.selectedFunction = fn
            }
        case .s3:
            if let bucket = s3VM.buckets.first(where: { $0.name == resourceID }) {
                s3VM.selectedBucket = bucket
            }
        case .alarms:
            if let alarm = alarmsVM.alarms.first(where: { $0.arn == resourceID }) {
                alarmsVM.selectedAlarm = alarm
            }
        case .logs:
            if let group = cloudWatchLogsBrowserVM.groups.first(where: { $0.arn == resourceID }) {
                cloudWatchLogsBrowserVM.selectedGroup = group
            }
        case .sns:
            if let topic = snsVM.topics.first(where: { $0.arn == resourceID }) {
                snsVM.selectedTopic = topic
            }
        case .codeCommit:
            if let repo = codeCommitVM.repositories.first(where: { $0.id == resourceID }) {
                codeCommitVM.selectedRepository = repo
            }
        case .rds:
            if let db = rdsVM.databases.first(where: { $0.arn == resourceID }) {
                rdsVM.selectedDatabase = db
            }
        case .route53:
            if let zone = route53VM.zones.first(where: { $0.id == resourceID }) {
                route53VM.selectedZone = zone
            }
        }
    }

    private func applyQuickJumpSearch(service: AWSService, query: String) {
        if service == .s3, s3BrowsingBucket != nil {
            s3TransferVM.leaveBrowser()
            s3VM.leaveObjectBrowser()
            s3BrowsingBucket = nil
        }
        selectedService = service
        destination = .resources

        switch service {
        case .ec2:
            ec2VM.stateFilter = "All"
            ec2VM.searchText = query
        case .autoScaling:
            autoScalingVM.searchText = query
        case .ebsVolumes:
            volumesVM.stateFilter = "All"
            volumesVM.searchText = query
        case .ebsSnapshots:
            snapshotsVM.stateFilter = "All"
            snapshotsVM.searchText = query
        case .loadBalancers:
            elbVM.kindFilter = "All"
            elbVM.searchText = query
        case .targetGroups:
            elbVM.targetTypeFilter = "All"
            elbVM.groupSearchText = query
        case .securityGroups:
            securityGroupsVM.searchText = query
        case .lambda:
            lambdaVM.searchText = query
        case .s3:
            s3VM.bucketSearchText = query
        case .alarms:
            alarmsVM.stateFilter = "All"
            alarmsVM.kindFilter = nil
            alarmsVM.searchText = query
        case .logs:
            cloudWatchLogsBrowserVM.searchText = query
        case .sns:
            snsVM.kindFilter = nil
            snsVM.searchText = query
        case .codeCommit:
            codeCommitVM.searchText = query
        case .rds:
            rdsVM.kindFilter = nil
            rdsVM.searchText = query
        case .route53:
            route53VM.searchText = query
        }
    }
}
