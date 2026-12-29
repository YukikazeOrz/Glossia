import SwiftUI
import UIKit

/// Visual tokens for Glossia following Apple iOS 26 Human Interface Guidelines.
/// Content uses crisp semantic surfaces and editorial typography; controls use Liquid Glass.
public enum GlossiaTheme {
    // MARK: - Editorial Typography
    public static func headwordFont(size: CGFloat = 34) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }

    public static func editorialTitleFont(size: CGFloat = 24) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }

    public static let phoneticFont: Font = .system(.subheadline, design: .monospaced)
    public static let intervalFont: Font = .system(.caption2, design: .monospaced).weight(.semibold)

    // MARK: - Concentric Corner Radii
    public static let heroRadius: CGFloat = 28
    public static let cardRadius: CGFloat = 22
    public static let innerRadius: CGFloat = 16

    // MARK: - Semantic Colors
    public static func cefrColor(for level: CEFRLevel) -> Color {
        switch level {
        case .b2: return .teal
        case .c1: return .indigo
        case .c2: return .purple
        case .general: return .blue
        }
    }

    public static func ratingColor(for rating: FSRSRating) -> Color {
        switch rating {
        case .again: return .red
        case .hard: return .orange
        case .good: return .green
        case .easy: return .blue
        }
    }

    public static func deckColor(for deck: WordDeck) -> Color {
        switch deck {
        case .c1c2Core: return .indigo
        case .academic: return .blue
        case .grePrecision: return .purple
        case .idiomatic: return .teal
        case .onlineSaved: return .orange
        }
    }

    /// Subtle ambient gradient backdrop behind hero areas so floating Liquid Glass bars refract depth.
    public static func ambientBackdrop(accent: Color = .indigo) -> LinearGradient {
        LinearGradient(
            colors: [
                accent.opacity(0.14),
                Color.cyan.opacity(0.06),
                Color(.systemGroupedBackground)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Clean elevated content card strictly reserved for reading surfaces (never stacked glass-on-glass).
public struct EditorialCard<Content: View>: View {
    private let padding: CGFloat
    private let cornerRadius: CGFloat
    private let content: () -> Content

    public init(
        padding: CGFloat = 18,
        cornerRadius: CGFloat = GlossiaTheme.cardRadius,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.content = content
    }

    public var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.75)
            )
    }
}
