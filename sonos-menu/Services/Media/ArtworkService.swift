//
//  ArtworkService.swift
//  sonos-menu
//

import AppKit

final class ArtworkService {

    private let cache = ArtworkThemeCache()
    private let extractor = ArtworkThemeExtractor()
    private let artworkDataStore: ArtworkDataStore

    init(artworkDataStore: ArtworkDataStore = .shared) {
        self.artworkDataStore = artworkDataStore
    }

    func theme(artworkURL: URL?) async -> ArtworkTheme {
        guard let artworkURL else { return .default }

        if let cached = await cache.theme(for: artworkURL) {
            return cached
        }
        
        do {
            let data = try await artworkDataStore.data(for: artworkURL)
            guard let image = NSImage(data: data) else { return .default }
            let theme = extractor.extract(from: image)
            await cache.store(theme, for: artworkURL)
            return theme
        } catch {
            return .default
        }
    }
}
