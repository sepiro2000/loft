import SwiftUI

/// "Verdant Loft" design tokens — bright light palette with green-family accents.
enum Theme {
    // MARK: - Base palette

    static let backgroundDeep   = Color(red: 0.946, green: 0.967, blue: 0.937)  // #F1F6EF cream-mint
    static let backgroundMid    = Color(red: 0.961, green: 0.976, blue: 0.953)  // #F5F9F3
    static let surfaceWarm      = Color(red: 0.992, green: 1.000, blue: 0.984)  // #FDFFFB card fill
    static let surfaceWarmHi    = Color(red: 0.929, green: 0.961, blue: 0.918)  // hovered card
    static let borderWarm       = Color(red: 0.815, green: 0.882, blue: 0.788)  // #D0E1C9
    static let borderWarmSubtle = Color(red: 0.886, green: 0.929, blue: 0.871)  // #E2EDDE

    static let textPrimary      = Color(red: 0.075, green: 0.157, blue: 0.106)  // #13281B  deep green
    static let textSecondary    = Color(red: 0.345, green: 0.443, blue: 0.369)  // #58715E
    static let textTertiary     = Color(red: 0.553, green: 0.624, blue: 0.557)  // #8DA08E

    // MARK: - Green accent ladder (light → dark)

    static let limeLight        = Color(red: 0.835, green: 0.965, blue: 0.741)  // #D5F6BD
    static let lime             = Color(red: 0.706, green: 0.918, blue: 0.529)  // #B4EA87
    static let spring           = Color(red: 0.408, green: 0.871, blue: 0.561)  // #68DE8F
    static let verdant          = Color(red: 0.149, green: 0.745, blue: 0.412)  // #26BE69
    static let mint             = Color(red: 0.494, green: 0.871, blue: 0.769)  // #7EDEC4
    static let sage             = Color(red: 0.435, green: 0.694, blue: 0.486)  // #6FB17C
    static let forest           = Color(red: 0.137, green: 0.522, blue: 0.302)  // #23854D
    static let springPale       = Color(red: 0.886, green: 0.984, blue: 0.804)  // #E2FBCD
    static let forestDeep       = Color(red: 0.063, green: 0.349, blue: 0.184)  // #10592F

    // Compatibility aliases — primary accent + glow tint
    static var amber: Color { spring }
    static var coral: Color { verdant }

    // MARK: - Gradients

    static let primaryGradient = LinearGradient(
        colors: [lime, verdant],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let backgroundGradient = LinearGradient(
        colors: [backgroundDeep, backgroundMid],
        startPoint: .top,
        endPoint: .bottom
    )

    static let glowGradient = RadialGradient(
        colors: [spring.opacity(0.32), spring.opacity(0)],
        center: .topLeading,
        startRadius: 0,
        endRadius: 680
    )

    static let secondaryGlow = RadialGradient(
        colors: [mint.opacity(0.26), mint.opacity(0)],
        center: UnitPoint(x: 0.95, y: 0.12),
        startRadius: 0,
        endRadius: 520
    )

    static let sidebarMaterial = LinearGradient(
        colors: [backgroundDeep.opacity(0.95), backgroundMid.opacity(0.85)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let cardSurface = LinearGradient(
        colors: [surfaceWarm, surfaceWarm.opacity(0.85)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cardSurfaceHover = LinearGradient(
        colors: [Color.white, surfaceWarm],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - Per-category gradients
    //
    // Each category gets a distinct hue while staying in a light/bright range so
    // dark icon glyphs remain readable. Loft's brand greens (lime/spring/verdant)
    // still anchor primary surfaces; cards branch out for visual separation.

    static func gradient(for category: StorageCategory) -> LinearGradient {
        let colors = gradientColors(for: category)
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static func gradientColors(for category: StorageCategory) -> [Color] {
        switch category {
        case .applications:
            // lavender → indigo
            return [Color(red: 0.769, green: 0.808, blue: 0.961),
                    Color(red: 0.510, green: 0.620, blue: 0.910)]
        case .developer:
            // lime → verdant (brand green stays here)
            return [lime, verdant]
        case .documents:
            // pale gold → amber
            return [Color(red: 1.000, green: 0.886, blue: 0.612),
                    Color(red: 0.988, green: 0.722, blue: 0.349)]
        case .downloads:
            // coral light → coral
            return [Color(red: 1.000, green: 0.741, blue: 0.659),
                    Color(red: 0.996, green: 0.557, blue: 0.494)]
        case .desktop:
            // peach → orange
            return [Color(red: 1.000, green: 0.831, blue: 0.667),
                    Color(red: 0.992, green: 0.667, blue: 0.404)]
        case .photos:
            // rose → pink
            return [Color(red: 1.000, green: 0.722, blue: 0.835),
                    Color(red: 0.957, green: 0.486, blue: 0.643)]
        case .media:
            // light purple → violet
            return [Color(red: 0.812, green: 0.722, blue: 1.000),
                    Color(red: 0.647, green: 0.498, blue: 0.910)]
        case .mail:
            // cyan light → teal
            return [Color(red: 0.659, green: 0.890, blue: 0.918),
                    Color(red: 0.380, green: 0.745, blue: 0.808)]
        case .iCloudDrive:
            // sky light → sky
            return [Color(red: 0.722, green: 0.871, blue: 0.965),
                    Color(red: 0.439, green: 0.706, blue: 0.918)]
        case .trash:
            // warm gray
            return [Color(red: 0.835, green: 0.812, blue: 0.788),
                    Color(red: 0.643, green: 0.616, blue: 0.580)]
        case .timeMachine:
            // periwinkle → indigo
            return [Color(red: 0.722, green: 0.737, blue: 0.949),
                    Color(red: 0.510, green: 0.529, blue: 0.882)]
        case .systemData:
            // warm sunset orange (attention-grabbing — the mystery category)
            return [Color(red: 1.000, green: 0.808, blue: 0.514),
                    Color(red: 0.988, green: 0.580, blue: 0.302)]
        case .other:
            // muted warm gray — clearly "not measurable"
            return [Color(red: 0.741, green: 0.733, blue: 0.706),
                    Color(red: 0.541, green: 0.529, blue: 0.502)]
        }
    }

    static func tintColor(for category: StorageCategory) -> Color {
        // Take the deeper end of each gradient as the legend / accent tint.
        gradientColors(for: category).last ?? spring
    }

    // MARK: - Shadows

    struct Shadow {
        let color: Color
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat
    }

    static let cardShadow = Shadow(
        color: Color(red: 0.10, green: 0.20, blue: 0.10).opacity(0.10),
        radius: 18, x: 0, y: 8
    )

    static let glowShadow = Shadow(
        color: spring.opacity(0.36),
        radius: 22, x: 0, y: 8
    )

    // MARK: - Typography helpers

    static func heroFont(size: CGFloat = 56) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func titleFont(size: CGFloat = 22) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }

    static func sectionLabelFont() -> Font {
        .system(size: 11, weight: .semibold, design: .default)
    }
}

// MARK: - View modifiers

extension View {
    /// Apply the card chrome — soft white fill, thin green border, soft drop shadow.
    func cardChrome(cornerRadius: CGFloat = 18) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.cardSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Theme.borderWarm.opacity(0.9),
                                Theme.borderWarmSubtle.opacity(0.55)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: Theme.cardShadow.color,
                radius: Theme.cardShadow.radius,
                x: Theme.cardShadow.x,
                y: Theme.cardShadow.y
            )
    }

    func gradientForeground(_ gradient: LinearGradient) -> some View {
        self.foregroundStyle(gradient)
    }
}
