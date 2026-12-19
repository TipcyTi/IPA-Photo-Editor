import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageCodecError: LocalizedError {
    case invalidDimensions
    case contextUnavailable
    case unsupportedImage

    var errorDescription: String? {
        switch self {
        case .invalidDimensions, .unsupportedImage:
            return "无法读取这张照片"
        case .contextUnavailable:
            return "无法准备图像"
        }
    }
}

enum ImageCodec {
    /// Large enough for detailed retouching, bounded so an unbounded phone
    /// camera image cannot exhaust memory alongside the 800 x 800 model.
    static let maximumPixelSize = 3072

    static func decode(_ data: Data, maximumPixelSize: Int = maximumPixelSize) throws -> RasterImage {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else {
            throw ImageCodecError.unsupportedImage
        }

        // ImageIO applies EXIF orientation and downsamples during decode.
        // Never use UIImage orientation metadata: it is easy to draw and mask
        // in different coordinate spaces.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceShouldCacheOriginalImage: false
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              image.width > 0, image.height > 0 else {
            throw ImageCodecError.unsupportedImage
        }
        return try RasterImage(cgImage: image)
    }

    static func pngData(from raster: RasterImage) -> Data? {
        guard let image = raster.makeCGImage() else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}

