import CoreGraphics
import XCTest
@testable import Mend

final class MaskRasterizerTests: XCTestCase {
    func testDabFollowsTopLeftNormalizedCoordinates() {
        let width = 101
        let height = 101
        let stroke = BrushStroke(points: [CGPoint(x: 0.25, y: 0.2)], width: 0.1)
        let mask = MaskRasterizer.rasterize(strokes: [stroke], width: width, height: height)

        // Center is (25.25, 20.2), radius is 5.05. A vertically flipped
        // implementation would put the dab around row 80 instead of row 20.
        XCTAssertGreaterThan(mask.pixels[20 * width + 25], 250)
        XCTAssertEqual(mask.pixels[80 * width + 25], 0)
        XCTAssertEqual(mask.pixels[20 * width + 75], 0)
        let bounds = try? XCTUnwrap(mask.bounds)
        XCTAssertEqual(bounds?.minY, 15)
        XCTAssertEqual(bounds?.maxY, 25)
        XCTAssertEqual(mask.pixels.count, width * height)
    }

    func testDiagonalStrokeIsATrajectoryNotAPresetShape() {
        let side = 201
        let stroke = BrushStroke(
            points: [CGPoint(x: 0.1, y: 0.1), CGPoint(x: 0.9, y: 0.9)],
            width: 0.02
        )
        let mask = MaskRasterizer.rasterize(strokes: [stroke], width: side, height: side)
        XCTAssertGreaterThan(mask.pixels[100 * side + 100], 250)
        // Corners of the bounding box are far from the painted diagonal.
        XCTAssertEqual(mask.pixels[30 * side + 165], 0)
        XCTAssertEqual(mask.pixels[165 * side + 30], 0)
        XCTAssertGreaterThan(mask.pixels[30 * side + 30], 200)
    }

    func testBrushWidthChangesSweptRadius() {
        let side = 401
        let point = CGPoint(x: 0.5, y: 0.5)
        let thin = MaskRasterizer.rasterize(
            strokes: [BrushStroke(points: [point], width: 0.05)],
            width: side,
            height: side
        )
        let thick = MaskRasterizer.rasterize(
            strokes: [BrushStroke(points: [point], width: 0.10)],
            width: side,
            height: side
        )
        // Diameters are 20.05 px and 40.1 px.
        XCTAssertGreaterThan(thin.pixels[200 * side + 209], 200)
        XCTAssertEqual(thin.pixels[200 * side + 212], 0)
        XCTAssertGreaterThan(thick.pixels[200 * side + 215], 200)
        XCTAssertEqual(thick.pixels[200 * side + 224], 0)
        XCTAssertGreaterThan(thick.bounds?.width ?? 0, thin.bounds?.width ?? 0)
    }

    func testMultiSegmentPathHasNoGapsAtJoinedEvents() {
        let side = 200
        let points = [
            CGPoint(x: 0.15, y: 0.3),
            CGPoint(x: 0.45, y: 0.3),
            CGPoint(x: 0.45, y: 0.7),
            CGPoint(x: 0.8, y: 0.7)
        ]
        let mask = MaskRasterizer.rasterize(
            strokes: [BrushStroke(points: points, width: 0.04)],
            width: side,
            height: side
        )
        // Pixel-space vertices are (30,60) -> (90,60) -> (90,140) -> (160,140).
        XCTAssertGreaterThan(mask.pixels[60 * side + 45], 200)
        XCTAssertGreaterThan(mask.pixels[100 * side + 90], 200)
        XCTAssertGreaterThan(mask.pixels[140 * side + 125], 200)
        // Inside the bounding rectangle, away from the painted polyline.
        XCTAssertEqual(mask.pixels[140 * side + 45], 0)
        XCTAssertEqual(mask.pixels[60 * side + 160], 0)
    }

    func testModelMaskUsesUniformRegionScale() {
        let region = CropRegion(originX: 100, originY: 50, side: 800)
        let stroke = BrushStroke(points: [CGPoint(x: 0.5, y: 0.5)], width: 0.04)
        let mask = MaskRasterizer.rasterizeForModel(
            strokes: [stroke],
            imageWidth: 1000,
            imageHeight: 500,
            region: region
        )
        XCTAssertEqual(mask.width, 800)
        XCTAssertEqual(mask.height, 800)
        // (500,250) in image pixels -> (400,200) in the region -> (400,200) in the model.
        XCTAssertGreaterThan(mask.pixels[200 * 800 + 400], 250)
        // 20 px source radius maps to the same 20 px radius at unit scale.
        XCTAssertGreaterThan(mask.pixels[200 * 800 + 417], 128)
        XCTAssertEqual(mask.pixels[200 * 800 + 424], 0)
    }

    func testOutOfBoundsTraceIsClippedNotCrashed() {
        let stroke = BrushStroke(
            points: [CGPoint(x: -0.2, y: 0.5), CGPoint(x: 0.2, y: 0.5)],
            width: 0.15
        )
        let mask = MaskRasterizer.rasterize(strokes: [stroke], width: 100, height: 100)
        XCTAssertNotNil(mask.bounds)
        XCTAssertGreaterThan(mask.pixels[50 * 100 + 5], 200)
        XCTAssertEqual(mask.pixels[50 * 100 + 95], 0)
    }
}
