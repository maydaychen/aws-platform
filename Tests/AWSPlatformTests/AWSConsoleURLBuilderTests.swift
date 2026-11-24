import XCTest
@testable import AWSPlatform

final class AWSConsoleURLBuilderTests: XCTestCase {
    private let standardPrincipal = "arn:aws:sts::123456789012:assumed-role/ReadOnly/test"
    private let chinaPrincipal = "arn:aws-cn:sts::123456789012:assumed-role/ReadOnly/test"
    private let govPrincipal = "arn:aws-us-gov:sts::123456789012:assumed-role/ReadOnly/test"

    func testBuildsConsoleURLsForAllSupportedTargetsInStandardPartition() {
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .ec2Instance(id: "i-0123456789abcdef0", region: "ap-northeast-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://ap-northeast-1.console.aws.amazon.com/ec2/home?region=ap-northeast-1#InstanceDetails:instanceId=i-0123456789abcdef0"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .autoScalingGroup(name: "web asg", region: "us-west-2"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-west-2.console.aws.amazon.com/ec2/home?region=us-west-2#AutoScalingGroupDetails:id=web%20asg;view=details"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .ebsVolume(id: "vol-0123456789abcdef0", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/ec2/home?region=us-east-1#VolumeDetails:volumeId=vol-0123456789abcdef0"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .ebsSnapshot(id: "snap-0123456789abcdef0", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/ec2/home?region=us-east-1#SnapshotDetails:snapshotId=snap-0123456789abcdef0"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .securityGroup(id: "sg-0123456789abcdef0", region: "eu-central-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://eu-central-1.console.aws.amazon.com/ec2/home?region=eu-central-1#SecurityGroup:groupId=sg-0123456789abcdef0"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .loadBalancer(arn: "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/api/123", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/ec2/home?region=us-east-1#LoadBalancer:loadBalancerArn=arn%3Aaws%3Aelasticloadbalancing%3Aus-east-1%3A123456789012%3Aloadbalancer%2Fapp%2Fapi%2F123"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .targetGroup(arn: "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/api/456", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/ec2/home?region=us-east-1#TargetGroup:targetGroupArn=arn%3Aaws%3Aelasticloadbalancing%3Aus-east-1%3A123456789012%3Atargetgroup%2Fapi%2F456"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .lambdaFunction(name: "process-orders", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/lambda/home?region=us-east-1#/functions/process-orders?tab=configure"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .s3Bucket(name: "my-bucket", region: "ap-southeast-1", prefix: "logs/2026/"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://s3.console.aws.amazon.com/s3/buckets/my-bucket?region=ap-southeast-1&prefix=logs%2F2026%2F"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .s3Object(bucket: "my-bucket", key: "logs/app.json.gz", region: "ap-southeast-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://s3.console.aws.amazon.com/s3/object/my-bucket?region=ap-southeast-1&prefix=logs%2Fapp.json.gz"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .cloudWatchAlarm(name: "High CPU", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/cloudwatch/home?region=us-east-1#alarmsV2:alarm/High%20CPU"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .cloudWatchLogGroup(name: "/aws/lambda/fn-a", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/cloudwatch/home?region=us-east-1#logsV2:log-groups/log-group/$252Faws$252Flambda$252Ffn-a"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .snsTopic(arn: "arn:aws:sns:us-east-1:123456789012:alerts", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/sns/v3/home?region=us-east-1#/topic/arn%3Aaws%3Asns%3Aus-east-1%3A123456789012%3Aalerts"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .codeCommitRepository(name: "infra-repo", region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/codesuite/codecommit/repositories/infra-repo/browse?region=us-east-1"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .rdsDatabase(identifier: "orders-db", kind: .instance, region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/rds/home?region=us-east-1#database:id=orders-db;is-cluster=false"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .rdsDatabase(identifier: "aurora-cluster", kind: .cluster, region: "us-east-1"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/rds/home?region=us-east-1#database:id=aurora-cluster;is-cluster=true"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .route53HostedZone(zoneID: "/hostedzone/Z123456ABC"),
                                     principalARN: standardPrincipal)?.absoluteString,
            "https://us-east-1.console.aws.amazon.com/route53/v2/hostedzones#ListRecordSets/Z123456ABC"
        )
    }

    func testRespectsChinaAndGovCloudPartitionsAndRejectsInvalidInputs() {
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .ec2Instance(id: "i-12345678", region: "cn-north-1"),
                                     principalARN: chinaPrincipal)?.absoluteString,
            "https://cn-north-1.console.amazonaws.cn/ec2/home?region=cn-north-1#InstanceDetails:instanceId=i-12345678"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .s3Bucket(name: "cn-logs", region: "cn-northwest-1"),
                                     principalARN: chinaPrincipal)?.absoluteString,
            "https://s3.console.amazonaws.cn/s3/buckets/cn-logs?region=cn-northwest-1"
        )
        XCTAssertEqual(
            AWSConsoleURLBuilder.url(for: .route53HostedZone(zoneID: "Z999"),
                                     principalARN: govPrincipal)?.absoluteString,
            "https://us-gov-west-1.console.amazonaws-us-gov.com/route53/v2/hostedzones#ListRecordSets/Z999"
        )

        // Mismatched partition vs region, unsupported partition, invalid region, empty or control characters must return nil.
        XCTAssertNil(AWSConsoleURLBuilder.url(for: .ec2Instance(id: "i-12345678", region: "us-east-1"), principalARN: chinaPrincipal))
        XCTAssertNil(AWSConsoleURLBuilder.url(for: .ec2Instance(id: "i-12345678", region: "us-iso-east-1"), principalARN: "arn:aws-iso:sts::123456789012:assumed-role/r/s"))
        XCTAssertNil(AWSConsoleURLBuilder.url(for: .ec2Instance(id: "i-12345678", region: "invalid"), principalARN: standardPrincipal))
        XCTAssertNil(AWSConsoleURLBuilder.url(for: .ec2Instance(id: "  ", region: "us-east-1"), principalARN: standardPrincipal))
        XCTAssertNil(AWSConsoleURLBuilder.url(for: .s3Object(bucket: "b", key: "bad\nkey", region: "us-east-1"), principalARN: standardPrincipal))
        XCTAssertNil(AWSConsoleURLBuilder.url(for: .route53HostedZone(zoneID: "bad zone!"), principalARN: standardPrincipal))
    }
}
