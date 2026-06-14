import SwiftUI

/// Bright cream-mint app background with two soft green radial glows.
/// (Filename kept as WarmBackground.swift for git continuity — content is the Verdant theme.)
struct WarmBackground: View {
    var body: some View {
        ZStack {
            Theme.backgroundGradient
                .ignoresSafeArea()
            Theme.glowGradient
                .ignoresSafeArea()
            Theme.secondaryGlow
                .ignoresSafeArea()
        }
    }
}

#Preview {
    WarmBackground()
        .frame(width: 900, height: 600)
}
