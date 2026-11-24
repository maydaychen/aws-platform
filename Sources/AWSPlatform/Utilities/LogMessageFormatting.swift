import Foundation
import SwiftUI

struct FormattedLogJSON: Equatable, Sendable {
    let prefix: String?
    let prettyJSON: String
}

enum LogMessageFormatting {
    static let defaultMaxJSONBytes = 131_072
    static let defaultMaxHighlights = 100

    static func extractJSON(from message: String, maxBytes: Int = defaultMaxJSONBytes) -> FormattedLogJSON? {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.utf8.count > 1, trimmed.utf8.count <= maxBytes else { return nil }

        let objectStart = trimmed.firstIndex(of: "{")
        let arrayStart = trimmed.firstIndex(of: "[")
        let startIndex: String.Index
        let closingCharacter: Character
        switch (objectStart, arrayStart) {
        case (let obj?, let arr?):
            if obj <= arr {
                startIndex = obj
                closingCharacter = "}"
            } else {
                startIndex = arr
                closingCharacter = "]"
            }
        case (let obj?, nil):
            startIndex = obj
            closingCharacter = "}"
        case (nil, let arr?):
            startIndex = arr
            closingCharacter = "]"
        case (nil, nil):
            return nil
        }

        guard let endIndex = trimmed.lastIndex(of: closingCharacter), endIndex > startIndex else { return nil }
        let afterEnd = trimmed[trimmed.index(after: endIndex)...]
        guard afterEnd.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }

        let prefixSlice = trimmed[..<startIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        if startIndex > trimmed.startIndex {
            let previousChar = trimmed[trimmed.index(before: startIndex)]
            let validBoundary = previousChar.unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) }
                || previousChar == ":"
            guard validBoundary else { return nil }
        }

        let jsonSlice = String(trimmed[startIndex...endIndex])
        guard let data = jsonSlice.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data, options: []),
              object is [String: Any] || object is [Any],
              let prettyData = try? JSONSerialization.data(
                  withJSONObject: object,
                  options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ),
              let pretty = String(data: prettyData, encoding: .utf8) else {
            return nil
        }

        return FormattedLogJSON(prefix: prefixSlice.isEmpty ? nil : prefixSlice, prettyJSON: pretty)
    }

    static func highlightTerms(localQuery: String, filterPattern: String) -> [String] {
        let localTrimmed = localQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !localTrimmed.isEmpty {
            return deduplicatedTerms(
                localTrimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init),
                minimumLength: 1
            )
        }

        let filterTrimmed = filterPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !filterTrimmed.isEmpty else { return [] }

        if filterTrimmed.hasPrefix("{") {
            let quoted = quotedLiterals(in: filterTrimmed)
            if !quoted.isEmpty {
                return deduplicatedTerms(quoted, minimumLength: 2)
            }
        }

        let ignoredKeywords: Set<String> = ["AND", "OR", "NOT", "IS", "TRUE", "FALSE", "NULL", "EXISTS"]
        let punctuation = CharacterSet(charactersIn: "\"'{}()[]=!<>|&,?$*-")
        let cleaned = String(filterTrimmed.unicodeScalars.map {
            punctuation.contains($0) ? " " : Character($0)
        })
        let rawTokens = cleaned
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { !ignoredKeywords.contains($0.uppercased()) && !$0.hasPrefix(".") }
        return deduplicatedTerms(rawTokens, minimumLength: 2)
    }

    static func highlightRanges(
        in text: String,
        terms: [String],
        maxHighlights: Int = defaultMaxHighlights
    ) -> [Range<String.Index>] {
        guard !text.isEmpty, !terms.isEmpty, maxHighlights > 0 else { return [] }

        let orderedTerms = deduplicatedTerms(terms, minimumLength: 1)
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs < rhs
            }

        var collected: [Range<String.Index>] = []
        for term in orderedTerms {
            guard collected.count < maxHighlights else { break }
            var searchStart = text.startIndex
            while searchStart < text.endIndex, collected.count < maxHighlights,
                  let range = text.range(of: term, options: [.caseInsensitive], range: searchStart..<text.endIndex) {
                let overlaps = collected.contains { existing in
                    range.lowerBound < existing.upperBound && range.upperBound > existing.lowerBound
                }
                if !overlaps {
                    collected.append(range)
                }
                searchStart = range.upperBound > searchStart ? range.upperBound : text.index(after: searchStart)
            }
        }
        return collected.sorted { $0.lowerBound < $1.lowerBound }
    }

    static func highlightedText(
        _ text: String,
        terms: [String],
        maxHighlights: Int = defaultMaxHighlights
    ) -> Text {
        let ranges = highlightRanges(in: text, terms: terms, maxHighlights: maxHighlights)
        guard !ranges.isEmpty else { return Text(verbatim: text) }

        var pieces: [(text: String, isHighlighted: Bool)] = []
        var cursor = text.startIndex
        for range in ranges {
            if cursor < range.lowerBound {
                pieces.append((String(text[cursor..<range.lowerBound]), false))
            }
            pieces.append((String(text[range]), true))
            cursor = range.upperBound
        }
        if cursor < text.endIndex {
            pieces.append((String(text[cursor...]), false))
        }

        func build(_ slice: ArraySlice<(text: String, isHighlighted: Bool)>) -> Text {
            guard slice.count > 1 else {
                guard let piece = slice.first else { return Text("") }
                if piece.isHighlighted {
                    return Text(verbatim: piece.text)
                        .bold()
                        .underline(true, color: .orange)
                        .foregroundColor(.orange)
                }
                return Text(verbatim: piece.text)
            }
            let mid = slice.startIndex + slice.count / 2
            return build(slice[..<mid]) + build(slice[mid...])
        }

        return build(pieces[...])
    }

    private static func quotedLiterals(in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #""([^"\\]*(?:\\.[^"\\]*)*)""#) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let swiftRange = Range(match.range(at: 1), in: text) else { return nil }
            let token = String(text[swiftRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            return token.hasPrefix("$") ? nil : token
        }
    }

    private static func deduplicatedTerms(_ raw: [String], minimumLength: Int) -> [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for entry in raw {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= minimumLength else { continue }
            let lowered = trimmed.lowercased()
            guard seen.insert(lowered).inserted else { continue }
            result.append(trimmed)
            if result.count >= 12 { break }
        }
        return result
    }
}
