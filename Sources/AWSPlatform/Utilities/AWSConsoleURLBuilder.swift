import Foundation
import SotoCore

enum AWSConsoleTarget: Hashable, Sendable {
    case ec2Instance(id: String, region: String)
    case autoScalingGroup(name: String, region: String)
    case ebsVolume(id: String, region: String)
    case ebsSnapshot(id: String, region: String)
    case loadBalancer(arn: String, region: String)
    case targetGroup(arn: String, region: String)
    case securityGroup(id: String, region: String)
    case lambdaFunction(name: String, region: String)
    case s3Bucket(name: String, region: String?, prefix: String? = nil)
    case s3Object(bucket: String, key: String, region: String? = nil)
    case cloudWatchAlarm(name: String, region: String)
    case cloudWatchLogGroup(name: String, region: String)
    case snsTopic(arn: String, region: String)
    case codeCommitRepository(name: String, region: String)
    case rdsDatabase(identifier: String, kind: RDSResourceKind, region: String)
    case route53HostedZone(zoneID: String)
}

enum AWSConsoleURLBuilder {
    private enum Partition: String {
        case standard = "aws"
        case china = "aws-cn"
        case govCloud = "aws-us-gov"

        var domainSuffix: String {
            switch self {
            case .standard: return "console.aws.amazon.com"
            case .china: return "console.amazonaws.cn"
            case .govCloud: return "console.amazonaws-us-gov.com"
            }
        }

        var defaultGlobalRegion: String {
            switch self {
            case .standard: return "us-east-1"
            case .china: return "cn-northwest-1"
            case .govCloud: return "us-gov-west-1"
            }
        }

        var expectedSotoPartition: AWSPartition {
            switch self {
            case .standard: return .aws
            case .china: return .awscn
            case .govCloud: return .awsusgov
            }
        }
    }

    static func url(for target: AWSConsoleTarget, principalARN: String? = nil) -> URL? {
        switch target {
        case .ec2Instance(let id, let region):
            guard isSafeToken(id), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/ec2/home?region=\(region)#InstanceDetails:instanceId=\(encode(id))")

        case .autoScalingGroup(let name, let region):
            guard isSafeToken(name), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/ec2/home?region=\(region)#AutoScalingGroupDetails:id=\(encode(name));view=details")

        case .ebsVolume(let id, let region):
            guard isSafeToken(id), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/ec2/home?region=\(region)#VolumeDetails:volumeId=\(encode(id))")

        case .ebsSnapshot(let id, let region):
            guard isSafeToken(id), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/ec2/home?region=\(region)#SnapshotDetails:snapshotId=\(encode(id))")

        case .loadBalancer(let arn, let region):
            guard isSafeToken(arn), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/ec2/home?region=\(region)#LoadBalancer:loadBalancerArn=\(encode(arn))")

        case .targetGroup(let arn, let region):
            guard isSafeToken(arn), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/ec2/home?region=\(region)#TargetGroup:targetGroupArn=\(encode(arn))")

        case .securityGroup(let id, let region):
            guard isSafeToken(id), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/ec2/home?region=\(region)#SecurityGroup:groupId=\(encode(id))")

        case .lambdaFunction(let name, let region):
            guard isSafeToken(name), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/lambda/home?region=\(region)#/functions/\(encode(name))?tab=configure")

        case .s3Bucket(let name, let region, let prefix):
            guard isSafeToken(name), let partition = resolvePartition(principalARN: principalARN, region: region) else { return nil }
            var queryItems: [String] = []
            if let region, isValidRegion(region, partition: partition) {
                queryItems.append("region=\(region)")
            }
            if let prefix, !prefix.isEmpty {
                guard !hasControlCharacters(prefix) else { return nil }
                queryItems.append("prefix=\(encode(prefix))")
            }
            let query = queryItems.isEmpty ? "" : "?\(queryItems.joined(separator: "&"))"
            return makeURL("https://s3.\(partition.domainSuffix)/s3/buckets/\(encode(name))\(query)")

        case .s3Object(let bucket, let key, let region):
            guard isSafeToken(bucket), !key.isEmpty, !hasControlCharacters(key),
                  let partition = resolvePartition(principalARN: principalARN, region: region) else { return nil }
            var queryItems: [String] = []
            if let region, isValidRegion(region, partition: partition) {
                queryItems.append("region=\(region)")
            }
            queryItems.append("prefix=\(encode(key))")
            return makeURL("https://s3.\(partition.domainSuffix)/s3/object/\(encode(bucket))?\(queryItems.joined(separator: "&"))")

        case .cloudWatchAlarm(let name, let region):
            guard isSafeToken(name), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/cloudwatch/home?region=\(region)#alarmsV2:alarm/\(encode(name))")

        case .cloudWatchLogGroup(let name, let region):
            guard isSafeToken(name), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/cloudwatch/home?region=\(region)#logsV2:log-groups/log-group/\(encodeLogsV2Segment(name))")

        case .snsTopic(let arn, let region):
            guard isSafeToken(arn), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/sns/v3/home?region=\(region)#/topic/\(encode(arn))")

        case .codeCommitRepository(let name, let region):
            guard isSafeToken(name), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            return makeURL("https://\(host)/codesuite/codecommit/repositories/\(encode(name))/browse?region=\(region)")

        case .rdsDatabase(let identifier, let kind, let region):
            guard isSafeToken(identifier), let host = regionalHost(region: region, principalARN: principalARN) else { return nil }
            let isCluster = kind == .cluster ? "true" : "false"
            return makeURL("https://\(host)/rds/home?region=\(region)#database:id=\(encode(identifier));is-cluster=\(isCluster)")

        case .route53HostedZone(let zoneID):
            guard let normalized = Route53HostedZone.normalizedID(zoneID),
                  let partition = resolvePartition(principalARN: principalARN, region: nil) else { return nil }
            let host = "\(partition.defaultGlobalRegion).\(partition.domainSuffix)"
            return makeURL("https://\(host)/route53/v2/hostedzones#ListRecordSets/\(normalized)")
        }
    }

    private static func regionalHost(region: String, principalARN: String?) -> String? {
        guard let partition = resolvePartition(principalARN: principalARN, region: region),
              isValidRegion(region, partition: partition) else { return nil }
        return "\(region).\(partition.domainSuffix)"
    }

    private static func resolvePartition(principalARN: String?, region: String?) -> Partition? {
        if let principalARN, !principalARN.isEmpty {
            let parts = principalARN.split(separator: ":", maxSplits: 5, omittingEmptySubsequences: false)
            guard parts.count == 6, parts[0] == "arn", ["iam", "sts"].contains(String(parts[2])),
                  let parsed = Partition(rawValue: String(parts[1])) else { return nil }
            if let region, !region.isEmpty, !isValidRegion(region, partition: parsed) {
                return nil
            }
            return parsed
        }
        guard let region, !region.isEmpty else { return .standard }
        guard isRegionSyntaxValid(region) else { return nil }
        switch Region(rawValue: region).partition {
        case .aws: return .standard
        case .awscn: return .china
        case .awsusgov: return .govCloud
        default: return nil
        }
    }

    private static func isValidRegion(_ region: String, partition: Partition) -> Bool {
        isRegionSyntaxValid(region) && Region(rawValue: region).partition == partition.expectedSotoPartition
    }

    private static func isRegionSyntaxValid(_ region: String) -> Bool {
        !hasControlCharacters(region)
            && region.range(of: "^[a-z]{2,4}(?:-[a-z0-9]+)+-[0-9]+\\z", options: .regularExpression) != nil
    }

    private static func isSafeToken(_ value: String) -> Bool {
        !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !hasControlCharacters(value)
    }

    private static func hasControlCharacters(_ value: String) -> Bool {
        value.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }

    private static func encode(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_.~"))
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /// CloudWatch Logs V2 console routes double-encode `/` inside log group names as `$252F`.
    private static func encodeLogsV2Segment(_ value: String) -> String {
        encode(value).replacingOccurrences(of: "%", with: "$25")
    }

    private static func makeURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw), url.scheme == "https", url.host?.isEmpty == false else { return nil }
        return url
    }
}
