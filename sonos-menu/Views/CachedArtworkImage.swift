//
//  CachedArtworkImage.swift
//  sonos-menu
//

import AppKit
import SwiftUI

struct CachedArtworkImage<Content: View, Placeholder: View>: View {
    let url: URL?
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                content(Image(nsImage: image))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else {
                image = nil
                return
            }

            do {
                let data = try await ArtworkDataStore.shared.data(for: url)
                guard !Task.isCancelled else { return }
                image = NSImage(data: data)
            } catch {
                guard !Task.isCancelled else { return }
                image = nil
            }
        }
    }
}
