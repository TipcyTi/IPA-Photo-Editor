import CoreGraphics
import Foundation

struct PixelBounds: Equatable, Sendable {
    let minX: Int
    let minY: Int
    let maxX: Int
    let maxY: Int

    var width: Int { maxX - minX + 1 }
    var height: Int { maxY - minY + 1 }

    var cgRect: CGRect {
        CGRect(x: minX, y: minY, width: width, height: height)
    }
}

struct CoverageMask: @unchecked Sendable {
    let width: Int
    let height: Int
    let pixels: [UInt8]
    let bounds: PixelBounds?
}

/// Rasterizes the actual trajectory as a swept disk (a round-capped,
/// round-joined polyline). There are no rectangles, ellipses or preset
/// regions: every covered pixel is within the brush radius of the sampled
/// pointer path.
enum MaskRasterizer {
    static let modelSide = 800

    static func rasterize(strokes: [BrushStroke], width: Int, height: Int) -> CoverageMask {
        rasterize(
            strokes: strokes,
            canvasWidth: width,
            canvasHeight: height,
            imageWidth: Double(width),
            imageHeight: Double(height),
            originX: 0,
            originY: 0,
            scale: 1
        )
    }

    /// One-channel mask for Core ML. The square context region is mapped
    /// uniformly to 800 x 800, so the painted footprint stays a circle under
    /// scaling rather than turning into an ellipse.
    static func rasterizeForModel(
        strokes: [BrushStroke],
        imageWidth: Int,
        imageHeight: Int,
        region: CropRegion
    ) -> CoverageMask {
        let scale = Double(modelSide) / region.side
        return rasterize(
            strokes: strokes,
            canvasWidth: modelSide,
            canvasHeight: modelSide,
            imageWidth: Double(imageWidth),
            imageHeight: Double(imageHeight),
            originX: region.originX,
            originY: region.originY,
            scale: scale
        )
    }

    private static func rasterize(
        strokes: [BrushStroke],
        canvasWidth: Int,
        canvasHeight: Int,
        imageWidth: Double,
        imageHeight: Double,
        originX: Double,
        originY: Double,
        scale: Double
    ) -> CoverageMask {
        var pixels = [UInt8](repeating: 0, count: canvasWidth * canvasHeight)
        guard canvasWidth > 0, canvasHeight > 0, !strokes.isEmpty else {
            return CoverageMask(width: canvasWidth, height: canvasHeight, pixels: pixels, bounds: nil)
        }

        var globalMinX = canvasWidth
        var globalMinY = canvasHeight
        var globalMaxX = -1
        var globalMaxY = -1

        pixels.withUnsafeMutableBufferPointer { buffer in
            for stroke in strokes where !stroke.points.isEmpty {
                let points = stroke.points.map { point in
                    (
                        x: (Double(point.x) * imageWidth - originX) * scale,
                        y: (Double(point.y) * imageHeight - originY) * scale
                    )
                }
                // A tap is a zero-length segment and therefore a round dab.
                let radius = max(0.01, Double(stroke.width) * imageWidth * 0.5 * scale)
                let segmentCount = max(1, points.count - 1)

                for segment in 0..<segmentCount {
                    let a = points[segment]
                    let b = points[min(segment + 1, points.count - 1)]
                    let dx = b.x - a.x
                    let dy = b.y - a.y
                    let lengthSquared = dx * dx + dy * dy

                    let xLow = max(0, Int(floor(min(a.x, b.x) - radius - 1)))
                    let xHigh = min(canvasWidth - 1, Int(ceil(max(a.x, b.x) + radius + 1)))
                    let yLow = max(0, Int(floor(min(a.y, b.y) - radius - 1)))
                    let yHigh = min(canvasHeight - 1, Int(ceil(max(a.y, b.y) + radius + 1)))
                    guard xLow <= xHigh, yLow <= yHigh else { continue }

                    for y in yLow...yHigh {
                        let py = Double(y) + 0.5
                        for x in xLow...xHigh {
                            let px = Double(x) + 0.5
                            let t: Double
                            if lengthSquared > 0 {
                                t = min(1, max(0, ((px - a.x) * dx + (py - a.y) * dy) / lengthSquared))
                            } else {
                                t = 0
                            }
                            let nearestX = a.x + t * dx
                            let nearestY = a.y + t * dy
                            let distance = hypot(px - nearestX, py - nearestY)
                            // One-pixel analytic anti-aliasing of the swept disk.
                            let coverage = radius - distance + 0.5
                            guard coverage > 0 else { continue }
                            let value = UInt8(min(255, max(0, Int((coverage * 255).rounded()))))
                            let index = y * canvasWidth + x
                            if value > buffer[index] {
                                buffer[index] = value
                                if x < globalMinX { globalMinX = x }
                                if x > globalMaxX { globalMaxX = x }
                                if y < globalMinY { globalMinY = y }
                                if y > globalMaxY { globalMaxY = y }
                            }
                        }
                    }
                }
            }
        }

        let bounds: PixelBounds?
        if globalMaxX >= globalMinX && globalMaxY >= globalMinY {
            bounds = PixelBounds(minX: globalMinX, minY: globalMinY, maxX: globalMaxX, maxY: globalMaxY)
        } else {
            bounds = nil
        }
        return CoverageMask(width: canvasWidth, height: canvasHeight, pixels: pixels, bounds: bounds)
    }
}

