import Foundation

extension ContentView {
    func loadedQuickJumpItems(scope: MonitoringScope) -> [QuickJumpItem] {
        var items: [QuickJumpItem] = []

        if ec2VM.scope == scope {
            let badge = AWSService.ec2.displayTitle(locale: locale)
            for item in ec2VM.instances {
                let ips = [item.privateIP, item.publicIP].compactMap { $0 }.joined(separator: " · ")
                let subtitle = ips.isEmpty ? item.instanceId : "\(item.instanceId) · \(ips)"
                items.append(QuickJumpItem(
                    id: "loaded.ec2.\(item.instanceId)",
                    section: .loadedResources,
                    title: item.name,
                    subtitle: subtitle,
                    badge: badge,
                    systemImage: AWSService.ec2.icon,
                    searchTokens: [item.instanceId, item.privateIP ?? "", item.publicIP ?? "", item.instanceType, item.vpcId ?? "", item.state],
                    action: .selectLoadedResource(service: .ec2, resourceID: item.instanceId)
                ))
            }
        }

        if autoScalingVM.scope == scope {
            let badge = AWSService.autoScaling.displayTitle(locale: locale)
            for group in autoScalingVM.groups {
                items.append(QuickJumpItem(
                    id: "loaded.asg.\(group.arn)",
                    section: .loadedResources,
                    title: group.name,
                    subtitle: group.arn,
                    badge: badge,
                    systemImage: AWSService.autoScaling.icon,
                    searchTokens: [group.arn, group.launchConfiguration ?? "", group.launchTemplate?.templateID ?? ""],
                    action: .selectLoadedResource(service: .autoScaling, resourceID: group.arn)
                ))
            }
        }

        if volumesVM.scope == scope {
            let badge = AWSService.ebsVolumes.displayTitle(locale: locale)
            for vol in volumesVM.resources {
                items.append(QuickJumpItem(
                    id: "loaded.vol.\(vol.id)",
                    section: .loadedResources,
                    title: vol.name,
                    subtitle: vol.id,
                    badge: badge,
                    systemImage: AWSService.ebsVolumes.icon,
                    searchTokens: [vol.id, vol.volumeType ?? "", vol.availabilityZone ?? ""] + vol.attachments.compactMap(\.instanceID),
                    action: .selectLoadedResource(service: .ebsVolumes, resourceID: vol.id)
                ))
            }
        }

        if snapshotsVM.scope == scope {
            let badge = AWSService.ebsSnapshots.displayTitle(locale: locale)
            for snap in snapshotsVM.resources {
                items.append(QuickJumpItem(
                    id: "loaded.snap.\(snap.id)",
                    section: .loadedResources,
                    title: snap.name,
                    subtitle: snap.id,
                    badge: badge,
                    systemImage: AWSService.ebsSnapshots.icon,
                    searchTokens: [snap.id, snap.volumeID ?? "", snap.description ?? ""],
                    action: .selectLoadedResource(service: .ebsSnapshots, resourceID: snap.id)
                ))
            }
        }

        if elbVM.scope == scope {
            let lbBadge = AWSService.loadBalancers.displayTitle(locale: locale)
            for lb in elbVM.loadBalancers {
                items.append(QuickJumpItem(
                    id: "loaded.lb.\(lb.arn)",
                    section: .loadedResources,
                    title: lb.name,
                    subtitle: lb.dnsName ?? lb.arn,
                    badge: lbBadge,
                    systemImage: AWSService.loadBalancers.icon,
                    searchTokens: [lb.arn, lb.dnsName ?? "", lb.kind],
                    action: .selectLoadedResource(service: .loadBalancers, resourceID: lb.arn)
                ))
            }
            let tgBadge = AWSService.targetGroups.displayTitle(locale: locale)
            for tg in elbVM.targetGroups {
                items.append(QuickJumpItem(
                    id: "loaded.tg.\(tg.arn)",
                    section: .loadedResources,
                    title: tg.name,
                    subtitle: tg.arn,
                    badge: tgBadge,
                    systemImage: AWSService.targetGroups.icon,
                    searchTokens: [tg.arn, tg.targetType, tg.protocolName ?? ""],
                    action: .selectLoadedResource(service: .targetGroups, resourceID: tg.arn)
                ))
            }
        }

        if securityGroupsVM.scope == scope {
            let badge = AWSService.securityGroups.displayTitle(locale: locale)
            for sg in securityGroupsVM.groups {
                items.append(QuickJumpItem(
                    id: "loaded.sg.\(sg.id)",
                    section: .loadedResources,
                    title: sg.name,
                    subtitle: "\(sg.id)\(sg.vpcID.map { " · \($0)" } ?? "")",
                    badge: badge,
                    systemImage: AWSService.securityGroups.icon,
                    searchTokens: [sg.id, sg.vpcID ?? ""],
                    action: .selectLoadedResource(service: .securityGroups, resourceID: sg.id)
                ))
            }
        }

        if lambdaVM.scope == scope {
            let badge = AWSService.lambda.displayTitle(locale: locale)
            for fn in lambdaVM.functions {
                items.append(QuickJumpItem(
                    id: "loaded.lambda.\(fn.functionName)",
                    section: .loadedResources,
                    title: fn.functionName,
                    subtitle: fn.arn ?? (fn.runtime ?? ""),
                    badge: badge,
                    systemImage: AWSService.lambda.icon,
                    searchTokens: [fn.arn ?? "", fn.runtime ?? ""],
                    action: .selectLoadedResource(service: .lambda, resourceID: fn.functionName)
                ))
            }
        }

        if s3VM.scope == scope {
            let badge = AWSService.s3.displayTitle(locale: locale)
            for bucket in s3VM.buckets {
                items.append(QuickJumpItem(
                    id: "loaded.s3.\(bucket.name)",
                    section: .loadedResources,
                    title: bucket.name,
                    subtitle: bucket.region ?? "",
                    badge: badge,
                    systemImage: AWSService.s3.icon,
                    searchTokens: [bucket.region ?? ""],
                    action: .selectLoadedResource(service: .s3, resourceID: bucket.name)
                ))
            }
        }

        if let alarmScope = alarmsVM.scope, matchesAlarmScope(alarmScope, scope) {
            let badge = AWSService.alarms.displayTitle(locale: locale)
            for alarm in alarmsVM.alarms {
                items.append(QuickJumpItem(
                    id: "loaded.alarm.\(alarm.arn)",
                    section: .loadedResources,
                    title: alarm.name,
                    subtitle: alarm.state,
                    badge: badge,
                    systemImage: AWSService.alarms.icon,
                    searchTokens: [alarm.arn, alarm.state],
                    action: .selectLoadedResource(service: .alarms, resourceID: alarm.arn)
                ))
            }
        }

        if cloudWatchLogsBrowserVM.scope == scope {
            let badge = AWSService.logs.displayTitle(locale: locale)
            for group in cloudWatchLogsBrowserVM.groups {
                items.append(QuickJumpItem(
                    id: "loaded.logs.\(group.arn)",
                    section: .loadedResources,
                    title: group.name,
                    subtitle: group.arn,
                    badge: badge,
                    systemImage: AWSService.logs.icon,
                    searchTokens: [group.arn],
                    action: .selectLoadedResource(service: .logs, resourceID: group.arn)
                ))
            }
        }

        if let snsScope = snsVM.scope, matchesSNSScope(snsScope, scope) {
            let badge = AWSService.sns.displayTitle(locale: locale)
            for topic in snsVM.topics {
                items.append(QuickJumpItem(
                    id: "loaded.sns.\(topic.arn)",
                    section: .loadedResources,
                    title: topic.name,
                    subtitle: topic.arn,
                    badge: badge,
                    systemImage: AWSService.sns.icon,
                    searchTokens: [topic.arn],
                    action: .selectLoadedResource(service: .sns, resourceID: topic.arn)
                ))
            }
        }

        if codeCommitVM.scope == scope {
            let badge = AWSService.codeCommit.displayTitle(locale: locale)
            for repo in codeCommitVM.repositories {
                items.append(QuickJumpItem(
                    id: "loaded.cc.\(repo.id)",
                    section: .loadedResources,
                    title: repo.name,
                    subtitle: repo.id,
                    badge: badge,
                    systemImage: AWSService.codeCommit.icon,
                    searchTokens: [repo.id],
                    action: .selectLoadedResource(service: .codeCommit, resourceID: repo.id)
                ))
            }
        }

        if rdsVM.scope == scope {
            let badge = AWSService.rds.displayTitle(locale: locale)
            for db in rdsVM.databases {
                items.append(QuickJumpItem(
                    id: "loaded.rds.\(db.arn)",
                    section: .loadedResources,
                    title: db.identifier,
                    subtitle: db.endpoint ?? db.arn,
                    badge: badge,
                    systemImage: AWSService.rds.icon,
                    searchTokens: [db.arn, db.endpoint ?? "", db.engine ?? ""],
                    action: .selectLoadedResource(service: .rds, resourceID: db.arn)
                ))
            }
        }

        if case .valid(let identity) = profileVM.profileStatus,
           let profile = profileVM.selectedProfile,
           route53VM.scope == Route53Scope(profile: profile, identity: identity) {
            let badge = AWSService.route53.displayTitle(locale: locale)
            for zone in route53VM.zones {
                items.append(QuickJumpItem(
                    id: "loaded.r53.\(zone.id)",
                    section: .loadedResources,
                    title: zone.name,
                    subtitle: zone.id,
                    badge: badge,
                    systemImage: AWSService.route53.icon,
                    searchTokens: [zone.id],
                    action: .selectLoadedResource(service: .route53, resourceID: zone.id)
                ))
            }
        }

        return items
    }
}
