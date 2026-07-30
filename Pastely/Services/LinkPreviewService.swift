//
//  LinkPreviewService.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation
import LinkPresentation
import OSLog

@MainActor
final class LinkPreviewService {
    static let shared = LinkPreviewService()

    private let cache = NSCache<NSURL, LPLinkMetadata>()
    private var inFlightRequests: [URL: Task<LPLinkMetadata?, Never>] = [:]

    private init() {
        cache.countLimit = 100
    }

    func fetchMetadata(for url: URL) async -> LPLinkMetadata? {
        if let cached = cache.object(forKey: url as NSURL) {
            return cached
        }

        if let request = inFlightRequests[url] {
            return await request.value
        }

        let request = Task<LPLinkMetadata?, Never> {
            let provider = LPMetadataProvider()

            do {
                return try await provider.startFetchingMetadata(for: url)
            } catch {
                if !Task.isCancelled {
                    AppLogger.clipboard.debug(
                        "Link metadata request failed for \(url.host ?? "unknown host")"
                    )
                }
                return nil
            }
        }
        inFlightRequests[url] = request

        let metadata = await request.value
        inFlightRequests[url] = nil

        if let metadata {
            cache.setObject(metadata, forKey: url as NSURL)
        }

        return metadata
    }
}
