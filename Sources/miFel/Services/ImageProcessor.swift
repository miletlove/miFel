import AppKit
import Foundation
import ImageIO

struct ProcessedImage {
    let data: Data
    let width: Int
    let height: Int
}

enum ImageProcessor {
    /// Respects EXIF orientation, resizes long edge <= maxDimension, composites onto white sRGB (for transparent PNGs), and exports JPEG.
    static func compressJPEG(fromFileURL url: URL, maxDimension: CGFloat = 1920, quality: CGFloat = 0.82) -> ProcessedImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return compressFromSource(source, maxDimension: maxDimension, quality: quality)
    }

    static func compressJPEG(from image: NSImage, maxDimension: CGFloat = 1920, quality: CGFloat = 0.82) -> ProcessedImage? {
        if let tiff = image.tiffRepresentation,
           let source = CGImageSourceCreateWithData(tiff as CFData, nil),
           let processed = compressFromSource(source, maxDimension: maxDimension, quality: quality) {
            return processed
        }
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        return renderOpaqueSRGBJPEG(cgImage: cgImage, maxDimension: maxDimension, quality: quality)
    }

    private static func compressFromSource(_ source: CGImageSource, maxDimension: CGFloat, quality: CGFloat) -> ProcessedImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxDimension)
        ]
        guard let orientedCG = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return renderOpaqueSRGBJPEG(cgImage: orientedCG, maxDimension: maxDimension, quality: quality)
    }

    private static func renderOpaqueSRGBJPEG(cgImage: CGImage, maxDimension: CGFloat, quality: CGFloat) -> ProcessedImage? {
        let origW = CGFloat(cgImage.width)
        let origH = CGFloat(cgImage.height)
        guard origW > 0, origH > 0 else { return nil }

        let scale = min(1.0, maxDimension / max(origW, origH))
        let targetW = max(1, Int((origW * scale).rounded()))
        let targetH = max(1, Int((origH * scale).rounded()))

        guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: nil,
                width: targetW,
                height: targetH,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: srgb,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else {
            return nil
        }

        // Fill opaque white so transparent PNG regions don't render black in JPEG
        ctx.setFillColor(CGColor(colorSpace: srgb, components: [1, 1, 1, 1])!)
        ctx.fill(CGRect(x: 0, y: 0, width: targetW, height: targetH))
        ctx.interpolationQuality = .high
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))

        guard let flatCG = ctx.makeImage() else { return nil }
        let rep = NSBitmapImageRep(cgImage: flatCG)
        guard let jpegData = rep.representation(using: .jpeg, properties: [.compressionFactor: quality]) else {
            return nil
        }
        return ProcessedImage(data: jpegData, width: targetW, height: targetH)
    }

    /// Reads file URLs FIRST (so copying an image file in Finder yields the actual full image, not a Finder icon thumbnail).
    static func imageFromPasteboard() -> (image: NSImage, sourceURL: URL?)? {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] {
            for url in urls {
                if let img = NSImage(contentsOf: url) {
                    return (img, url)
                }
            }
        }
        if let image = NSImage(pasteboard: pb) {
            return (image, nil)
        }
        return nil
    }
}
