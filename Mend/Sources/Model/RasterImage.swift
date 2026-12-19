import CoreGraphics
import CoreImage
import CoreVideo
import Foundation

/// Opaque RGBA8 pixels in sRGB. Row zero is the visual top row.
///
/// Keeping the editor's working pixels in one documented format makes the
/// mask merge deterministic: samples with zero mask coverage are never
/// touched, including their RGB values.
struct RasterImage: Equatable, @unchecked Sendable {
    static let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

    let width: Int
    let height: Int
    var pixels: [UInt8]

    init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(width > 0 && height > 0)
        precondition(pixels.count == width * height * 4)
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// Draws through an sRGB context so EXIF orientation and wide-gamut
    /// sources are normalized before any editing happens.
    init(cgImage: CGImage) throws {
        let w = cgImage.width
        let h = cgImage.height
        guard w > 0, h > 0 else { throw ImageCodecError.invalidDimensions }

        var data = [UInt8](repeating: 255, count: w * h * 4)
        let drawn = data.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                      data: base,
                      width: w,
                      height: h,
                      bitsPerComponent: 8,
                      bytesPerRow: w * 4,
                      space: RasterImage.srgb,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                          | CGBitmapInfo.byteOrder32Big.rawValue
                  ) else { return false }
            context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: w, height: h))
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { throw ImageCodecError.contextUnavailable }
        self.width = w
        self.height = h
        self.pixels = data
    }

    init(cvPixelBuffer buffer: CVPixelBuffer) throws {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        let w = CVPixelBufferGetWidth(buffer)
        let h = CVPixelBufferGetHeight(buffer)
        let format = CVPixelBufferGetPixelFormatType(buffer)

        if format == kCVPixelFormatType_32BGRA, let base = CVPixelBufferGetBaseAddress(buffer) {
            let stride = CVPixelBufferGetBytesPerRow(buffer)
            let source = base.assumingMemoryBound(to: UInt8.self)
            var output = [UInt8](repeating: 255, count: w * h * 4)
            for y in 0..<h {
                let row = source.advanced(by: y * stride)
                for x in 0..<w {
                    let s = x * 4
                    let d = (y * w + x) * 4
                    output[d] = row[s + 2]
                    output[d + 1] = row[s + 1]
                    output[d + 2] = row[s]
                    output[d + 3] = 255
                }
            }
            self.init(width: w, height: h, pixels: output)
            return
        }

        // A model's output pixel format is not part of its public image
        // contract. Core Image converts any other supported format for us.
        CVPixelBufferUnlockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferLockBaseAddress(buffer, .readOnly) }
        var output = [UInt8](repeating: 255, count: w * h * 4)
        let input = CIImage(cvPixelBuffer: buffer)
        let context = CIContext(options: [
            .workingColorSpace: RasterImage.srgb,
            .outputColorSpace: RasterImage.srgb
        ])
        output.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return }
            context.render(
                input,
                toBitmap: base,
                rowBytes: w * 4,
                bounds: CGRect(x: 0, y: 0, width: w, height: h),
                format: .RGBA8,
                colorSpace: RasterImage.srgb
            )
        }
        self.init(width: w, height: h, pixels: output)
    }

    func makeCGImage() -> CGImage? {
        let data = Data(pixels) as CFData
        guard let provider = CGDataProvider(data: data) else { return nil }
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
            .union(.byteOrder32Big)
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: RasterImage.srgb,
            bitmapInfo: info,
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }
}

