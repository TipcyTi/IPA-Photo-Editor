import CoreGraphics
import CoreVideo
import Foundation

struct InpaintPlan: @unchecked Sendable {
    let region: CropRegion
    let modelMask: CoverageMask
    let fullMask: CoverageMask
}

struct InpaintEdit: @unchecked Sendable {
    /// The model's 800 x 800 RGB prediction for the planned square region.
    let patch: RasterImage
    let region: CropRegion
    let strokes: [BrushStroke]
}

enum InpaintError: LocalizedError {
    case emptyMask
    case invalidMask
    case missingModel
    case missingImageInput
    case missingMaskInput
    case predictionFailed
    case invalidOutput
    case unexpectedOutputSize(Int, Int)

    var errorDescription: String? {
        switch self {
        case .emptyMask, .invalidMask:
            return "请先在照片上涂抹需要修补的区域"
        case .missingModel, .missingImageInput, .missingMaskInput, .invalidOutput:
            return "本机修补模型不可用"
        case .predictionFailed:
            return "本地修补未完成，请重试"
        case let .unexpectedOutputSize(width, height):
            return "模型返回了异常尺寸（\(width) × \(height)）"
        }
    }
}

enum InpaintProcessor {
    static func plan(image: RasterImage, strokes: [BrushStroke]) throws -> InpaintPlan {
        guard !strokes.isEmpty else { throw InpaintError.emptyMask }
        let fullMask = MaskRasterizer.rasterize(strokes: strokes, width: image.width, height: image.height)
        guard let bounds = fullMask.bounds else { throw InpaintError.emptyMask }
        let region = CropRegion.make(maskBounds: bounds, imageWidth: image.width, imageHeight: image.height)
        let modelMask = MaskRasterizer.rasterizeForModel(
            strokes: strokes,
            imageWidth: image.width,
            imageHeight: image.height,
            region: region
        )
        guard modelMask.bounds != nil else { throw InpaintError.invalidMask }
        return InpaintPlan(region: region, modelMask: modelMask, fullMask: fullMask)
    }

    /// Composites a stored prediction into all pixels covered by the actual
    /// stroke footprint. Alpha is the anti-aliased stroke coverage from 0 to
    /// 255; it is never expanded by a blur or morphology operation.
    static func apply(_ edit: InpaintEdit, to image: inout RasterImage) {
        let mask = MaskRasterizer.rasterize(strokes: edit.strokes, width: image.width, height: image.height)
        guard let bounds = mask.bounds else { return }
        let w = image.width
        let h = image.height
        let patchW = edit.patch.width
        let patchH = edit.patch.height
        guard patchW > 0, patchH > 0, edit.patch.pixels.count == patchW * patchH * 4 else { return }
        let region = edit.region
        let xScale = Double(patchW) / region.side
        let yScale = Double(patchH) / region.side
        image.pixels.withUnsafeMutableBufferPointer { destination in
            edit.patch.pixels.withUnsafeBufferPointer { prediction in
                mask.pixels.withUnsafeBufferPointer { coverage in
                    for y in max(0, bounds.minY)...min(h - 1, bounds.maxY) {
                        let sampleY = (Double(y) + 0.5 - region.originY) * yScale - 0.5
                        let py = min(max(sampleY, 0), Double(patchH - 1))
                        let y0 = Int(py.rounded(.down))
                        let y1 = min(y0 + 1, patchH - 1)
                        let fy = py - Double(y0)
                        let row = y * w

                        for x in max(0, bounds.minX)...min(w - 1, bounds.maxX) {
                            let alphaByte = Int(coverage[row + x])
                            guard alphaByte > 0 else { continue }

                            let sampleX = (Double(x) + 0.5 - region.originX) * xScale - 0.5
                            let px = min(max(sampleX, 0), Double(patchW - 1))
                            let x0 = Int(px.rounded(.down))
                            let x1 = min(x0 + 1, patchW - 1)
                            let fx = px - Double(x0)

                            let i00 = (y0 * patchW + x0) * 4
                            let i10 = (y0 * patchW + x1) * 4
                            let i01 = (y1 * patchW + x0) * 4
                            let i11 = (y1 * patchW + x1) * 4
                            let w00 = (1 - fx) * (1 - fy)
                            let w10 = fx * (1 - fy)
                            let w01 = (1 - fx) * fy
                            let w11 = fx * fy
                            let alpha = Double(alphaByte) / 255
                            let inverse = 1 - alpha
                            let destinationIndex = (row + x) * 4

                            for channel in 0..<3 {
                                let predicted = Double(prediction[i00 + channel]) * w00
                                    + Double(prediction[i10 + channel]) * w10
                                    + Double(prediction[i01 + channel]) * w01
                                    + Double(prediction[i11 + channel]) * w11
                                let original = Double(destination[destinationIndex + channel])
                                let mixed = original * inverse + predicted * alpha
                                destination[destinationIndex + channel] = UInt8(
                                    max(0, min(255, Int(mixed.rounded())))
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    /// Replays committed model patches over the untouched original raster.
    /// Undo/redo needs only the 800 x 800 patches, not a stack of full-size
    /// photographs, which keeps memory bounded across long editing sessions.
    static func rebuild(original: RasterImage, edits: [InpaintEdit], count: Int) -> RasterImage {
        var result = original
        guard count > 0 else { return result }
        for index in 0..<min(count, edits.count) {
            apply(edits[index], to: &result)
        }
        return result
    }
}

/// Creates tightly packed Core Video buffers expected by the Core ML image
/// contract. Input resampling is aspect-correct: both axes of a square
/// context region map to the same number of model pixels.
enum PixelBufferFactory {
    static let modelSide = 800

    static func imageBuffer(from image: RasterImage, region: CropRegion) throws -> CVPixelBuffer {
        let side = modelSide
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        var buffer: CVPixelBuffer?
        guard CVPixelBufferCreate(
            kCFAllocatorDefault,
            side,
            side,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &buffer
        ) == kCVReturnSuccess, let pixelBuffer = buffer else {
            throw InpaintError.invalidOutput
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let raw = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            throw InpaintError.invalidOutput
        }
        let base = raw.assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let w = image.width
        let h = image.height
        let pxScale = region.side / Double(side)

        image.pixels.withUnsafeBufferPointer { source in
            for modelY in 0..<side {
                let sampleY = region.originY + (Double(modelY) + 0.5) * pxScale - 0.5
                // Edge replication extends real border pixels into any
                // out-of-photo padding. No invented colors enter the model.
                let cy = min(max(sampleY, 0), Double(h - 1))
                let y0 = Int(cy.rounded(.down))
                let y1 = min(y0 + 1, h - 1)
                let fy = cy - Double(y0)
                let destinationRow = base.advanced(by: modelY * stride)

                for modelX in 0..<side {
                    let sampleX = region.originX + (Double(modelX) + 0.5) * pxScale - 0.5
                    let cx = min(max(sampleX, 0), Double(w - 1))
                    let x0 = Int(cx.rounded(.down))
                    let x1 = min(x0 + 1, w - 1)
                    let fx = cx - Double(x0)

                    let i00 = (y0 * w + x0) * 4
                    let i10 = (y0 * w + x1) * 4
                    let i01 = (y1 * w + x0) * 4
                    let i11 = (y1 * w + x1) * 4
                    let w00 = (1 - fx) * (1 - fy)
                    let w10 = fx * (1 - fy)
                    let w01 = (1 - fx) * fy
                    let w11 = fx * fy

                    let red = Double(source[i00]) * w00 + Double(source[i10]) * w10
                        + Double(source[i01]) * w01 + Double(source[i11]) * w11
                    let green = Double(source[i00 + 1]) * w00 + Double(source[i10 + 1]) * w10
                        + Double(source[i01 + 1]) * w01 + Double(source[i11 + 1]) * w11
                    let blue = Double(source[i00 + 2]) * w00 + Double(source[i10 + 2]) * w10
                        + Double(source[i01 + 2]) * w01 + Double(source[i11 + 2]) * w11

                    let out = modelX * 4
                    destinationRow[out] = UInt8(max(0, min(255, Int(blue.rounded()))))
                    destinationRow[out + 1] = UInt8(max(0, min(255, Int(green.rounded()))))
                    destinationRow[out + 2] = UInt8(max(0, min(255, Int(red.rounded()))))
                    destinationRow[out + 3] = 255
                }
            }
        }
        return pixelBuffer
    }

    static func maskBuffer(from coverage: CoverageMask) throws -> CVPixelBuffer {
        guard coverage.width > 0, coverage.height > 0,
              coverage.pixels.count == coverage.width * coverage.height else {
            throw InpaintError.invalidMask
        }
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        var buffer: CVPixelBuffer?
        guard CVPixelBufferCreate(
            kCFAllocatorDefault,
            coverage.width,
            coverage.height,
            kCVPixelFormatType_OneComponent8,
            attributes as CFDictionary,
            &buffer
        ) == kCVReturnSuccess, let pixelBuffer = buffer else {
            throw InpaintError.invalidMask
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }
        guard let destination = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            throw InpaintError.invalidMask
        }
        let stride = CVPixelBufferGetBytesPerRow(pixelBuffer)
        coverage.pixels.withUnsafeBytes { source in
            guard let sourceBase = source.baseAddress else { return }
            for y in 0..<coverage.height {
                destination.advanced(by: y * stride).copyMemory(
                    from: sourceBase.advanced(by: y * coverage.width),
                    byteCount: coverage.width
                )
            }
        }
        return pixelBuffer
    }
}
