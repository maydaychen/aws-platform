import Foundation

enum PermissionDiagnostic {
    private static let singleActionPattern =
        #"^[a-z][a-z0-9-]{1,31}:(?:[A-Za-z][A-Za-z0-9*]{1,63}|\*)\z"#
    private static let messageActionRegex =
        try? NSRegularExpression(pattern: #"\b([a-z][a-z0-9-]{1,31}:(?:[A-Z][A-Za-z0-9*]{2,63}|\*))(?![A-Za-z0-9*])"#)
    private static let unauthorizedPerformRegex =
        try? NSRegularExpression(
            pattern: #"not authorized to perform:\s*['"`]?\s*([a-z][a-z0-9-]{1,31}:(?:[A-Za-z][A-Za-z0-9*]{1,63}|\*))"#,
            options: [.caseInsensitive]
        )

    /// Extracts only a single validated IAM action token from an AWS authorization failure detail,
    /// discarding ARNs, account numbers, user identities, and raw response context.
    static func extractActionFromAWSError(_ detail: String?) -> String? {
        guard let detail, !detail.isEmpty, let regex = unauthorizedPerformRegex else { return nil }
        let range = NSRange(detail.startIndex..., in: detail)
        guard let match = regex.firstMatch(in: detail, range: range),
              let tokenRange = Range(match.range(at: 1), in: detail) else { return nil }
        let candidate = String(detail[tokenRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidAction(candidate) else { return nil }
        return candidate
    }

    static func extractActions(from message: String) -> [String] {
        guard !message.isEmpty, let regex = messageActionRegex else { return [] }
        let range = NSRange(message.startIndex..., in: message)
        var seen: Set<String> = []
        var actions: [String] = []
        for match in regex.matches(in: message, range: range) {
            guard let tokenRange = Range(match.range(at: 1), in: message) else { continue }
            let token = String(message[tokenRange])
            guard isValidAction(token), seen.insert(token).inserted else { continue }
            actions.append(token)
        }
        return actions
    }

    static func policySnippet(actions: [String]) -> String? {
        var seen: Set<String> = []
        let validActions = actions.filter { isValidAction($0) && seen.insert($0).inserted }
        guard !validActions.isEmpty else { return nil }
        let policy: [String: Any] = [
            "Version": "2012-10-17",
            "Statement": [
                [
                    "Effect": "Allow",
                    "Action": validActions,
                    "Resource": "*",
                ]
            ],
        ]
        guard let data = try? JSONSerialization.data(
            withJSONObject: policy,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        ) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func isValidAction(_ token: String) -> Bool {
        token.range(of: singleActionPattern, options: .regularExpression) != nil
    }
}
