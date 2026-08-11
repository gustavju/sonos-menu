//
//  AmbientBackgroundView.swift
//  sonos-menu
//

import SwiftUI

/// A low-cost, artwork-driven background made from softly blurred color fields.
struct AmbientBackgroundView: View {
    let theme: ArtworkTheme

    @State private var isDrifting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let blobSize = max(proxy.size.width * 1.45, 360)

            ZStack {
                Rectangle()
                    .fill(theme.background)

                colorField(
                    color: theme.secondaryBackground,
                    size: blobSize * 1.25,
                    opacity: 0.95,
                    restingOffset: CGSize(width: -blobSize * 0.36, height: -blobSize * 0.30),
                    driftingOffset: CGSize(width: -blobSize * 0.16, height: -blobSize * 0.44)
                )

                colorField(
                    color: theme.vibrant,
                    size: blobSize,
                    opacity: 0.32,
                    restingOffset: CGSize(width: blobSize * 0.30, height: -blobSize * 0.18),
                    driftingOffset: CGSize(width: blobSize * 0.42, height: -blobSize * 0.04)
                )

                colorField(
                    color: theme.vibrant,
                    size: blobSize * 0.92,
                    opacity: 0.20,
                    restingOffset: CGSize(width: -blobSize * 0.16, height: blobSize * 0.48),
                    driftingOffset: CGSize(width: -blobSize * 0.36, height: blobSize * 0.34)
                )

                Rectangle()
                    .fill(.black.opacity(0.38))

                Rectangle()
                    .fill(.white.opacity(0.018))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .onAppear { isDrifting = !reduceMotion }
            .onChange(of: reduceMotion) { _, reducedMotion in
                isDrifting = !reducedMotion
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    private func colorField(
        color: Color,
        size: CGFloat,
        opacity: Double,
        restingOffset: CGSize,
        driftingOffset: CGSize
    ) -> some View {
        Circle()
            .fill(color.opacity(opacity))
            .frame(width: size, height: size)
            .blur(radius: size * 0.16)
            .scaleEffect(isDrifting ? 1.08 : 0.96)
            .offset(isDrifting ? driftingOffset : restingOffset)
            .animation(
                reduceMotion
                    ? nil
                    : .easeInOut(duration: 15).repeatForever(autoreverses: true),
                value: isDrifting
            )
    }
}

#Preview {
    AmbientBackgroundView(theme: ArtworkTheme.default)
        .frame(width: 320, height: 420)
}
