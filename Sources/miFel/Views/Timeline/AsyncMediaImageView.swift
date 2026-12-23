import AppKit
import SwiftUI

final class MediaImageCache: @unchecked Sendable {
    static let shared = MediaImageCache()
    private let cache: NSCache<NSURL, NSImage> = {
        let c = NSCache<NSURL, NSImage>()
        c.countLimit = 120
        return c
    }()

    func image(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    func store(_ image: NSImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL)
    }
}

struct AsyncMediaImageView: View {
    let url: URL
    var contentMode: ContentMode = .fill

    @State private var loadedImage: NSImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image = loadedImage ?? MediaImageCache.shared.image(for: url) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if failed {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.12))
                    .overlay(
                        Label("图片缺失", systemImage: "photo")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    )
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.08))
            }
        }
        .task(id: url) {
            if let cached = MediaImageCache.shared.image(for: url) {
                loadedImage = cached
                failed = false
                return
            }
            let targetURL = url
            let image: NSImage? = await Task.detached(priority: .userInitiated) {
                NSImage(contentsOf: targetURL)
            }.value
            if let image {
                MediaImageCache.shared.store(image, for: targetURL)
                loadedImage = image
                failed = false
            } else {
                failed = true
            }
        }
    }
}
