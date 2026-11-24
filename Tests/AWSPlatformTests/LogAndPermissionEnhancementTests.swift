import SotoCore
import SwiftUI
import XCTest
@testable import AWSPlatform

private struct PermissionFixtureError: AWSErrorType {
    let errorCode: String
    let description: String
    var context: AWSErrorContext? { nil }

    init(errorCode: String, description: String) {
        self.errorCode = errorCode
        self.description = description
    }

    init?(errorCode: String, context: AWSErrorContext) {
        self.errorCode = errorCode
        self.description = context.message
    }
}

final class LogAndPermissionEnhancementTests: XCTestCase {
    func testLogMessageFormattingExtractsPureAndPrefixedJSONWithinByteLimit() {
        let pure = #"{"level":"ERROR","requestId":"req-1","nested":{"ok":true,"count":2}}"#
        let parsedPure = LogMessageFormatting.extractJSON(from: pure)
        XCTAssertNotNil(parsedPure)
        XCTAssertNil(parsedPure?.prefix)
        XCTAssertTrue(parsedPure?.prettyJSON.contains("\n") == true)
        XCTAssertTrue(parsedPure?.prettyJSON.contains(#""level" : "ERROR""#) == true)

        let prefixed = "2026-11-25T00:00:00Z INFO req-abc\t{\"status\":200,\"path\":\"/health\"}"
        let parsedPrefixed = LogMessageFormatting.extractJSON(from: prefixed)
        XCTAssertEqual(parsedPrefixed?.prefix, "2026-11-25T00:00:00Z INFO req-abc")
        XCTAssertTrue(parsedPrefixed?.prettyJSON.contains(#""path" : "/health""#) == true)

        let arrayMsg = #"[1, {"a": "b"}]"#
        XCTAssertNotNil(LogMessageFormatting.extractJSON(from: arrayMsg))

        XCTAssertNil(LogMessageFormatting.extractJSON(from: "Plain error {unclosed"))
        XCTAssertNil(LogMessageFormatting.extractJSON(from: "{\"ok\":true} trailing text"))
        XCTAssertNil(LogMessageFormatting.extractJSON(from: pure, maxBytes: 16))
    }

    func testLogMessageFormattingHighlightTermsAndAttributedHighlightBounds() {
        XCTAssertEqual(
            LogMessageFormatting.highlightTerms(localQuery: "timeout ERROR timeout", filterPattern: "ignored"),
            ["timeout", "ERROR"]
        )
        XCTAssertEqual(
            LogMessageFormatting.highlightTerms(localQuery: "", filterPattern: #"{ $.level = "ERROR" && $.service = "auth" }"#),
            ["ERROR", "auth"]
        )
        XCTAssertEqual(
            LogMessageFormatting.highlightTerms(localQuery: "", filterPattern: "?WARN ?Timeout -health"),
            ["WARN", "Timeout", "health"]
        )

        let repeated = String(repeating: "error ", count: 150)
        let ranges = LogMessageFormatting.highlightRanges(in: repeated, terms: ["ERROR"], maxHighlights: 10)
        XCTAssertEqual(ranges.count, 10)
        for range in ranges {
            XCTAssertEqual(String(repeated[range]).lowercased(), "error")
        }
    }

    func testPermissionDiagnosticExtractsSafeActionAndBuildsValidPolicySnippet() throws {
        let awsDetail = "User: arn:aws:sts::123456789012:assumed-role/Dev/alice is not authorized to perform: ec2:DescribeInstances on resource: arn:aws:ec2:us-east-1:123456789012:instance/*"
        let action = PermissionDiagnostic.extractActionFromAWSError(awsDetail)
        XCTAssertEqual(action, "ec2:DescribeInstances")

        // Must ignore invalid tokens or strings lacking "not authorized to perform:"
        XCTAssertNil(PermissionDiagnostic.extractActionFromAWSError("Access denied for arn:aws:iam::123456789012:role/Dev"))

        let error = PermissionFixtureError(errorCode: "AccessDenied", description: awsDetail)
        let userMessage = UserFacingError.message(for: error)
        XCTAssertEqual(userMessage, "AWS permission denied. Check ec2:DescribeInstances permission for this profile.")
        XCTAssertFalse(userMessage.contains("123456789012"))
        XCTAssertFalse(userMessage.contains("alice"))

        let zhTranslated = L10n.text(userMessage, locale: Locale(identifier: "zh-Hans"))
        XCTAssertEqual(zhTranslated, "AWS 权限被拒绝。请检查当前 Profile 的 ec2:DescribeInstances 权限。")

        let s3Prompt = "S3 permission denied. Check `s3:ListAllMyBuckets`, `s3:GetBucketLocation`, and `s3:ListBucket` for this profile."
        let extracted = PermissionDiagnostic.extractActions(from: s3Prompt)
        XCTAssertEqual(extracted, ["s3:ListAllMyBuckets", "s3:GetBucketLocation", "s3:ListBucket"])

        let snippet = try XCTUnwrap(PermissionDiagnostic.policySnippet(actions: extracted))
        let jsonData = try XCTUnwrap(snippet.data(using: .utf8))
        let parsed = try XCTUnwrap(try JSONSerialization.jsonObject(with: jsonData) as? [String: Any])
        XCTAssertEqual(parsed["Version"] as? String, "2012-10-17")
        let statements = try XCTUnwrap(parsed["Statement"] as? [[String: Any]])
        XCTAssertEqual(statements.count, 1)
        XCTAssertEqual(statements[0]["Effect"] as? String, "Allow")
        XCTAssertEqual(statements[0]["Action"] as? [String], ["s3:ListAllMyBuckets", "s3:GetBucketLocation", "s3:ListBucket"])
        XCTAssertEqual(statements[0]["Resource"] as? String, "*")

        // Wildcard IAM actions extract cleanly while prose around Resource: * is ignored
        XCTAssertEqual(
            PermissionDiagnostic.extractActions(from: "Check `s3:*` and `ec2:Describe*` permissions."),
            ["s3:*", "ec2:Describe*"]
        )
        XCTAssertEqual(
            PermissionDiagnostic.extractActions(
                from: "CloudWatch alarm access was denied. Check cloudwatch:DescribeAlarms. Reading composite alarms requires this action with Resource: *."
            ),
            ["cloudwatch:DescribeAlarms"]
        )

        // Fallback NSError path also extracts explicit action while stripping identity/ARN details
        let nsError = NSError(
            domain: "AWS",
            code: 403,
            userInfo: [
                NSLocalizedDescriptionKey: "AccessDenied: User arn:aws:iam::123456789012:user/dev is not authorized to perform: logs:FilterLogEvents on resource: arn:aws:logs:us-east-1:123456789012:log-group:/aws/lambda/fn"
            ]
        )
        XCTAssertEqual(
            UserFacingError.message(for: nsError),
            "AWS permission denied. Check logs:FilterLogEvents permission for this profile."
        )

        // Generic access denied without explicit action still preserves fallback translation
        let generic = AWSResponseError(errorCode: "AccessDeniedException")
        XCTAssertEqual(UserFacingError.message(for: generic), "AWS permission denied. Check the selected profile and IAM permissions.")
    }
}
