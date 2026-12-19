import CoreGraphics
import XCTest
@testable import Mend

final class RasterImageTests: XCTestCase {
    private func distinctQuadrants() -> RasterImage {
        var pixels = [UInt8](repeating: 255, count: 4 * 4 * 4)
        for y in 0..<4 {
            for x in 0..<4 {
                let p = (y * 4 + x) * 4
                let top = y < 2
                let left = x < 2
                switch (top, left) {
                case (true, true): pixels[p] = 230; pixels[p + 1] = 20; pixels[p + 2] = 30
                case (true, false): pixels[p] = 15; pixels[p + 1] = 210; pixels[p + 2] = 40
                case (false, true): pixels[p] = 25; pixels[p + 1] = 50; pixels[p + 2] = 220
                case (false, false): pixels[p] = 235; pixels[p + 1] = 225; pixels[p + 2] = 200
                }
            }
        }
        return RasterImage(width: 4, height: 4, pixels: pixels)
    }

    func testCGImageRoundTripKeepsRowOrientationAndChannels() throws {
        let original = distinctQuadrants()
        let cgImage = try XCTUnwrap(original.makeCGImage())
        let restored = try RasterImage(cgImage: cgImage)
        XCTAssertEqual(restored.width, 4)
        XCTAssertEqual(restored.height, 4)
        XCTAssertEqual(restored, original)
    }

    func testLosslessPNGExportRoundTrip() throws {
        let original = distinctQuadrants()
        let png = try XCTUnwrap(ImageCodec.pngData(from: original))
        XCTAssertGreaterThan(png.count, 20)
        let decoded = try ImageCodec.decode(png, maximumPixelSize: 16)
        XCTAssertEqual(decoded.width, 4)
        XCTAssertEqual(decoded.height, 4)
        XCTAssertEqual(decoded, original)
    }
}

