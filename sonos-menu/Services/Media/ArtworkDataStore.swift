//
//  ArtworkDataStore.swift
//  sonos-menu
//

import Foundation

/// Shares artwork downloads between SwiftUI artwork views and theme extraction.
/// Data, rather than platform image objects, is cached so values remain safe to
/// pass across actor boundaries.
actor ArtworkDataStore {
    static let shared = ArtworkDataStore()

    private let capacity = 100
    private let session: URLSession
    private var cache: [URL: Data] = [:]
    private var inFlight: [URL: Task<Data, Error>] = [:]

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
            return
        }

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 10
        self.session = URLSession(configuration: configuration)
    }

    func data(for url: URL) async throws -> Data {
        if let cached = cache[url] {
            return cached
        }

        if let task = inFlight[url] {
            return try await task.value
        }

        let session = self.session
        let task = Task<Data, Error> {
            let (data, response) = try await session.data(from: url)
            guard let response = response as? HTTPURLResponse,
                  (200..<300).contains(response.statusCode) else {
                throw URLError(.badServerResponse)
            }
            return data
        }
        inFlight[url] = task

        do {
            let data = try await task.value
            inFlight[url] = nil
            store(data, for: url)
            return data
        } catch {
            inFlight[url] = nil
            throw error
        }
    }

    private func store(_ data: Data, for url: URL) {
        if cache.count >= capacity, let oldestURL = cache.keys.first {
            cache.removeValue(forKey: oldestURL)
        }
        cache[url] = data
    }
}
