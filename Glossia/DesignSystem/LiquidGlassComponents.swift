import SwiftUI
import UIKit

/// Reusable iOS 26 Liquid Glass UI primitives for controls, badges, and floating toolbars.
/// Respects `accessibilityReduceTransparency` automatically.
public struct GlassPillBadge: View {
    public let title: String
    public var systemImage: String?
    public var tint: Color?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(_ title: String, systemImage: String? = nil, tint: Color? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
            }
            Text(title)
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(tint ?? .primary)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .modifier(AdaptiveGlassCapsuleModifier(tint: tint?.opacity(0.14), interactive: false, reduceTransparency: reduceTransparency))
    }
}

/// Interactive Liquid Glass capsule button used inside `GlassEffectContainer` control clusters.
public struct GlassActionPill: View {
    public let title: String
    public let systemImage: String
    public var tint: Color?
    public var isActive: Bool
    public let action: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(
        _ title: String,
        systemImage: String,
        tint: Color? = nil,
        isActive: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        self.isActive = isActive
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .symbolEffect(.bounce, value: isActive)
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(isActive ? (tint ?? .accentColor) : .primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .modifier(
                AdaptiveGlassCapsuleModifier(
                    tint: isActive ? (tint ?? .accentColor).opacity(0.22) : tint?.opacity(0.12),
                    interactive: true,
                    reduceTransparency: reduceTransparency
                )
            )
        }
        .buttonStyle(.plain)
    }
}

/// Applies native iOS 26 `.glassEffect` or an accessible opaque fallback when Reduce Transparency is enabled.
public struct AdaptiveGlassCapsuleModifier: ViewModifier {
    let tint: Color?
    let interactive: Bool
    let reduceTransparency: Bool

    public func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(
                    Capsule()
                        .fill(Color(.tertiarySystemBackground))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                )
        } else {
            content
                .glassEffect(resolvedGlass, in: .capsule)
        }
    }

    private var resolvedGlass: Glass {
        var glass = Glass.regular
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
}

/// Applies native iOS 26 `.glassEffect` in a rounded rectangle container for floating docks/bars.
public struct AdaptiveGlassPanelModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )
        } else {
            content
                .glassEffect(resolvedGlass, in: .rect(cornerRadius: cornerRadius))
        }
    }

    private var resolvedGlass: Glass {
        var glass = Glass.regular
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glass
    }
}

public extension View {
    func glossiaGlassPanel(
        cornerRadius: CGFloat = 22,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(AdaptiveGlassPanelModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }
}
