//
//  ArtworkThemeCache.swift
//  sonos-menu
//
import Foundation

actor ArtworkThemeCache {

    private let capacity = 100
    private var cache: [URL: ArtworkTheme] = [:]

    func theme(for url: URL) -> ArtworkTheme? {
        cache[url]
    }

    func store(_ theme: ArtworkTheme, for url: URL) {
        if cache[url] == nil, cache.count >= capacity, let oldestURL = cache.keys.first {
            cache.removeValue(forKey: oldestURL)
        }
        cache[url] = theme
    }

    func clear() {
        cache.removeAll()
    }
}
