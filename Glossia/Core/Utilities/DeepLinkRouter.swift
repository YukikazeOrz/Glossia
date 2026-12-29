import Foundation

/// Parses app-level deep links such as `glossia://word/ephemeral` (e.g., from WidgetKit).
public enum DeepLinkRouter {
    public enum Destination: Equatable, Sendable {
        case word(String)
        case study
    }

    public static func parse(_ url: URL) -> Destination? {
        guard url.scheme?.lowercased() == GlossiaSharedConstants.deepLinkScheme else {
            return nil
        }

        switch url.host?.lowercased() {
        case "word":
            let raw = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let decoded = raw.removingPercentEncoding ?? raw
            let normalized = TextTokenizer.normalizeWord(decoded)
            return normalized.isEmpty ? nil : .word(normalized)
        case "study":
            return .study
        default:
            return nil
        }
    }
}
