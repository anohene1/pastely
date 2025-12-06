//
//  LinkPreviewService.swift
//  Pastely
//
//  Created by Isaac Anohene on 02/12/2025.
//

import Foundation
import LinkPresentation
import AppKit

class LinkPreviewService {
    static let shared = LinkPreviewService()
    
    private var cache: [URL: LPLinkMetadata] = [:]
    
    func fetchMetadata(for url: URL) async -> LPLinkMetadata? {
        if let cached = cache[url] {
            return cached
        }
        
        // Create a new provider for each fetch (one-shot object)
        let metadataProvider = LPMetadataProvider()
        
        do {
            let metadata = try await metadataProvider.startFetchingMetadata(for: url)
            cache[url] = metadata
            return metadata
        } catch {
            return nil
        }
    }
    
    func fetchImage(for url: URL) async -> NSImage? {
        guard let metadata = await fetchMetadata(for: url) else { return nil }
        
        do {
            if let imageProvider = metadata.imageProvider {
                let data = try await imageProvider.loadItem(forTypeIdentifier: "public.image", options: nil)
                
                if let image = data as? NSImage {
                    return image
                } else if let data = data as? Data, let image = NSImage(data: data) {
                    return image
                } else if let url = data as? URL, let image = NSImage(contentsOf: url) {
                    return image
                }
            }
        } catch {
            // Failed to load image
        }

        return nil
    }
}
