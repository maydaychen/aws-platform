import AppKit
import SwiftUI

extension ContentView {
    var currentConsoleURL: URL? {
        guard case .valid(let identity) = profileVM.profileStatus,
              profileVM.isProfileReady,
              destination == .resources,
              let scope = currentMonitoringScope else { return nil }
        let region = profileVM.selectedRegion
        let principal = identity.arn

        let target: AWSConsoleTarget?
        switch selectedService {
        case .ec2:
            guard ec2VM.scope == scope, let instance = ec2VM.selectedInstance else { return nil }
            target = .ec2Instance(id: instance.instanceId, region: region)
        case .autoScaling:
            guard autoScalingVM.scope == scope, let group = autoScalingVM.selectedGroup,
                  autoScalingVM.groups.contains(group) else { return nil }
            target = .autoScalingGroup(name: group.name, region: region)
        case .ebsVolumes:
            guard volumesVM.scope == scope, let volume = volumesVM.selectedResource else { return nil }
            target = .ebsVolume(id: volume.id, region: region)
        case .ebsSnapshots:
            guard snapshotsVM.scope == scope, let snapshot = snapshotsVM.selectedResource else { return nil }
            target = .ebsSnapshot(id: snapshot.id, region: region)
        case .loadBalancers:
            guard elbVM.scope == scope, let lb = elbVM.selectedLoadBalancer else { return nil }
            target = .loadBalancer(arn: lb.arn, region: region)
        case .targetGroups:
            guard elbVM.scope == scope, let group = elbVM.selectedTargetGroup else { return nil }
            target = .targetGroup(arn: group.arn, region: region)
        case .securityGroups:
            guard securityGroupsVM.scope == scope, let group = securityGroupsVM.selectedGroup else { return nil }
            target = .securityGroup(id: group.id, region: region)
        case .lambda:
            guard lambdaVM.scope == scope, let function = lambdaVM.selectedFunction else { return nil }
            target = .lambdaFunction(name: function.functionName, region: region)
        case .s3:
            guard s3VM.scope == scope else { return nil }
            if let bucketName = s3BrowsingBucket {
                let knownRegion = s3VM.selectedBucket?.name == bucketName ? s3VM.selectedBucket?.region : nil
                if let object = s3VM.selectedObject, !object.isPrefix {
                    target = .s3Object(bucket: bucketName, key: object.key, region: knownRegion)
                } else {
                    let prefix = s3VM.selectedObject?.isPrefix == true ? s3VM.selectedObject?.key : s3VM.currentPrefix
                    target = .s3Bucket(name: bucketName, region: knownRegion, prefix: prefix)
                }
            } else if let bucket = s3VM.selectedBucket {
                target = .s3Bucket(name: bucket.name, region: bucket.region)
            } else {
                return nil
            }
        case .alarms:
            guard let alarmScope = alarmsVM.scope, matchesAlarmScope(alarmScope, scope),
                  let alarm = alarmsVM.selectedAlarm, alarmsVM.alarms.contains(alarm) else { return nil }
            target = .cloudWatchAlarm(name: alarm.name, region: region)
        case .logs:
            guard cloudWatchLogsBrowserVM.scope == scope,
                  let group = cloudWatchLogsBrowserVM.selectedGroup,
                  cloudWatchLogsBrowserVM.groups.contains(group) else { return nil }
            target = .cloudWatchLogGroup(name: group.name, region: region)
        case .sns:
            guard let snsScope = snsVM.scope, matchesSNSScope(snsScope, scope),
                  let topic = snsVM.selectedTopic, snsVM.topics.contains(topic) else { return nil }
            target = .snsTopic(arn: topic.arn, region: region)
        case .codeCommit:
            guard codeCommitVM.scope == scope,
                  let repo = codeCommitVM.selectedRepository,
                  codeCommitVM.repositories.contains(repo) else { return nil }
            target = .codeCommitRepository(name: repo.name, region: region)
        case .rds:
            guard rdsVM.scope == scope,
                  let db = rdsVM.selectedDatabase,
                  rdsVM.databases.contains(db) else { return nil }
            target = .rdsDatabase(identifier: db.identifier, kind: db.kind, region: region)
        case .route53:
            guard let profile = profileVM.selectedProfile,
                  let zone = route53VM.selectedZone,
                  route53VM.scope == Route53Scope(profile: profile, identity: identity) else { return nil }
            target = .route53HostedZone(zoneID: zone.id)
        }

        guard let target else { return nil }
        return AWSConsoleURLBuilder.url(for: target, principalARN: principal)
    }

    var ec2ConsoleAction: (() -> Void)? {
        guard let url = currentConsoleURL, selectedService == .ec2 else { return nil }
        return { NSWorkspace.shared.open(url) }
    }

    func openCurrentConsole() {
        guard let url = currentConsoleURL else { return }
        NSWorkspace.shared.open(url)
    }

    func matchesAlarmScope(_ alarmScope: AlarmScope, _ scope: MonitoringScope) -> Bool {
        alarmScope.profile == scope.profile
            && alarmScope.accountID == scope.accountID
            && alarmScope.principalID == scope.principalID
            && alarmScope.region == scope.region
            && alarmScope.configPath == scope.configPath
            && alarmScope.credentialsPath == scope.credentialsPath
    }

    func matchesSNSScope(_ snsScope: SNSScope, _ scope: MonitoringScope) -> Bool {
        snsScope.profile == scope.profile
            && snsScope.accountID == scope.accountID
            && snsScope.principalID == scope.principalID
            && snsScope.region == scope.region
            && snsScope.configPath == scope.configPath
            && snsScope.credentialsPath == scope.credentialsPath
    }
}
