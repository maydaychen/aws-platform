import SwiftUI

struct LogEventCardView: View {
    @Environment(\.locale) private var locale

    let timestamp: Date
    let streamName: String
    let ingestionTime: Date?
    let message: String
    var autoFormatJSON = true
    var highlightTerms: [String] = []

    @State private var showsFullMessage = false
    @State private var formattedOverride: Bool?

    private let previewLength = 2_000

    private var parsedJSON: FormattedLogJSON? {
        LogMessageFormatting.extractJSON(from: message)
    }

    private var usesFormattedJSON: Bool {
        parsedJSON != nil && (formattedOverride ?? autoFormatJSON)
    }

    private var fullDisplayedText: String {
        if message.isEmpty { return L10n.text("(empty message)", locale: locale) }
        if usesFormattedJSON, let parsed = parsedJSON {
            if let prefix = parsed.prefix {
                return "\(prefix)\n\(parsed.prettyJSON)"
            }
            return parsed.prettyJSON
        }
        return message
    }

    private var visibleText: String {
        let full = fullDisplayedText
        guard !showsFullMessage, full.count > previewLength else { return full }
        return String(full.prefix(previewLength)) + "\n" + L10n.text("[Preview truncated. Expand to read the full message.]", locale: locale)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(MonitoringDisplay.dateTime(timestamp))
                    .font(.caption.monospacedDigit())
                if parsedJSON != nil {
                    Text("JSON")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                }
                Spacer(minLength: 0)
                if parsedJSON != nil {
                    Button(L10n.text(usesFormattedJSON ? "Raw" : "Format JSON", locale: locale)) {
                        formattedOverride = !usesFormattedJSON
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
                CopyButton(value: fullDisplayedText, label: "Copy log message")
            }

            Text(streamName)
                .font(.caption.monospaced())
                .foregroundColor(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            if let ingestionTime {
                Text(L10n.format("Ingested %@", MonitoringDisplay.dateTime(ingestionTime), locale: locale))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Divider()

            LogMessageFormatting.highlightedText(visibleText, terms: highlightTerms)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if fullDisplayedText.count > previewLength {
                Button(showsFullMessage
                       ? L10n.text("Show preview", locale: locale)
                       : L10n.format("Show full message (%@ characters)", String(fullDisplayedText.count), locale: locale)) {
                    showsFullMessage.toggle()
                }
                .font(.caption)
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.07)))
    }
}
