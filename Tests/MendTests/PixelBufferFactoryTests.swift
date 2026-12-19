import CoreVideo
import XCTest
@testable import Mend

final class PixelBufferFactoryTests: XCTestCase {
    private func orientationRaster() -> RasterImage {
        var pixels = [UInt8](repeating: 0, count: 4 * 4 * 4)
        for y in 0..<4 {
            for x in 0..<4 {
                let offset = (y * 4 + x) * 4
                let top = y < 2
                let left = x < 2
                let color: (UInt8, UInt8, UInt8)
                switch (top, left) {
                case (true, true): color = (255, 0, 0)     // red: top-left
                case (true, false): color = (0, 255, 0)    // green: top-right
                case (false, true): color = (0, 0, 255)    // blue: bottom-left
                case (false, false): color = (255, 255, 255)
                }
                pixels[offset] = color.0
                pixels[offset + 1] = color.1
                pixels[offset + 2] = color.2
                pixels[offset + 3] = 255
            }
        }
        return RasterImage(width: 4, height: 4, pixels: pixels)
    }

    func testImageBufferIsUprightAndPackedAsBGRA() throws {
        let raster = orientationRaster()
        let region = CropRegion(originX: 0, originY: 0, side: 4)
        let buffer = try PixelBufferFactory.imageBuffer(from: raster, region: region)
        XCTAssertEqual(CVPixelBufferGetWidth(buffer), 800)
        XCTAssertEqual(CVPixelBufferGetHeight(buffer), 800)
        XCTAssertEqual(CVPixelBufferGetPixelFormatType(buffer), kCVPixelFormatType_32BGRA)

        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(buffer)

        func bgra(_ x: Int, _ y: Int) -> [UInt8] {
            let p = base.advanced(by: y * stride + x * 4)
            return [p[0], p[1], p[2], p[3]]
        }
        // Core ML receives B, G, R, A in memory order. The four quadrants
        // verify both row direction and channel order.
        XCTAssertEqual(bgra(10, 10), [0, 0, 255, 255])
        XCTAssertEqual(bgra(790, 10), [0, 255, 0, 255])
        XCTAssertEqual(bgra(10, 790), [255, 0, 0, 255])
        XCTAssertEqual(bgra(790, 790), [255, 255, 255, 255])
    }

    func testMaskBufferIsOneComponentEightAtExactSize() throws {
        let source: [UInt8] = [0, 128, 255, 1, 2, 3]
        let mask = CoverageMask(width: 3, height: 2, pixels: source, bounds: nil)
        let buffer = try PixelBufferFactory.maskBuffer(from: mask)
        XCTAssertEqual(CVPixelBufferGetWidth(buffer), 3)
        XCTAssertEqual(CVPixelBufferGetHeight(buffer), 2)
        XCTAssertEqual(CVPixelBufferGetPixelFormatType(buffer), kCVPixelFormatType_OneComponent8)

        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<2 {
            for x in 0..<3 {
                XCTAssertEqual(base[y * stride + x], source[y * 3 + x])
            }
        }
    }
}

