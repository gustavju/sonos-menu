//
//  ArtworkTheme.swift
//  sonos-menu
//

import SwiftUI

struct ArtworkTheme: Sendable {
    let vibrant: Color
    let background: Color
    let secondaryBackground: Color
    let foreground: Color

    static let `default` = ArtworkTheme(
        vibrant: .white,
        background: Color(.sRGB, white: 0.06, opacity: 1),
        secondaryBackground: Color(.sRGB, white: 0.13, opacity: 1),
        foreground: .white
    )
}
