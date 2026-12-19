import CoreGraphics
import XCTest
@testable import Mend

final class InpaintProcessorTests: XCTestCase {
    private func solidRaster(width: Int, height: Int, rgba: [UInt8]) -> RasterImage {
        precondition(rgba.count == 4)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for index in stride(from: 0, to: pixels.count, by: 4) {
            pixels[index] = rgba[0]
            pixels[index + 1] = rgba[1]
            pixels[index + 2] = rgba[2]
            pixels[index + 3] = rgba[3]
        }
        return RasterImage(width: width, height: height, pixels: pixels)
    }

    private func solidPatch(rgba: [UInt8]) -> RasterImage {
        solidRaster(width: 800, height: 800, rgba: rgba)
    }

    private func edit(stroke: BrushStroke, patch: RasterImage) throws -> InpaintEdit {
        // Use the same geometry helper that production uses.
        let image = solidRaster(width: 120, height: 80, rgba: [40, 50, 60, 255])
        let plan = try InpaintProcessor.plan(image: image, strokes: [stroke])
        return InpaintEdit(patch: patch, region: plan.region, strokes: [stroke])
    }

    func testMergeOnlyChangesCoveredPixelsAndUsesPredictionInside() throws {
        let w = 120
        let h = 80
        var image = solidRaster(width: w, height: h, rgba: [30, 60, 90, 255])
        let stroke = BrushStroke(points: [CGPoint(x: 0.5, y: 0.5)], width: 0.2)
        let plan = try InpaintProcessor.plan(
            image: solidRaster(width: w, height: h, rgba: [30, 60, 90, 255]),
            strokes: [stroke]
        )
        let patch = solidPatch(rgba: [210, 150, 100, 255])
        let committed = InpaintEdit(patch: patch, region: plan.region, strokes: [stroke])
        InpaintProcessor.apply(committed, to: &image)
        let coverage = plan.fullMask

        var fullyCovered = 0
        var partiallyCovered = 0
        for index in 0..<(w * h) {
            let alpha = coverage.pixels[index]
            let p = index * 4
            if alpha == 0 {
                XCTAssertEqual(Array(image.pixels[p..<p + 4]), [30, 60, 90, 255])
            } else if alpha == 255 {
                fullyCovered += 1
                XCTAssertEqual(Array(image.pixels[p..<p + 4]), [210, 150, 100, 255])
            } else {
                partiallyCovered += 1
                // Anti-aliased edge is a convex mix, never overshoot.
                XCTAssertGreaterThanOrEqual(Int(image.pixels[p]), 30)
                XCTAssertLessThanOrEqual(Int(image.pixels[p]), 210)
            }
        }
        // A 24 px diameter dab at this resolution has roughly 450 pixels;
        // boundary pixels are anti-aliased and counted separately below.
        XCTAssertGreaterThan(fullyCovered, 350)
        XCTAssertGreaterThan(partiallyCovered, 0)
        XCTAssertEqual(image.pixels.count, w * h * 4)
    }

    func testCoveredButUnpaintedPartsOfBoundingBoxStayUntouched() throws {
        let w = 160
        let h = 160
        var image = solidRaster(width: w, height: h, rgba: [11, 22, 33, 255])
        let stroke = BrushStroke(
            points: [CGPoint(x: 0.2, y: 0.2), CGPoint(x: 0.8, y: 0.8)],
            width: 0.035
        )
        let plan = try InpaintProcessor.plan(
            image: solidRaster(width: w, height: h, rgba: [11, 22, 33, 255]),
            strokes: [stroke]
        )
        let edit = InpaintEdit(patch: solidPatch(rgba: [240, 200, 160, 255]), region: plan.region, strokes: [stroke])
        InpaintProcessor.apply(edit, to: &image)
        // Points inside the bounding rectangle but away from the diagonal.
        for (x, y) in [(35, 125), (125, 35), (45, 125), (125, 45)] {
            let p = (y * w + x) * 4
            XCTAssertEqual(Array(image.pixels[p..<p + 4]), [11, 22, 33, 255], "unexpected edit at \(x),\(y)")
        }
        let center = (80 * w + 80) * 4
        XCTAssertEqual(Array(image.pixels[center..<center + 3]), [240, 200, 160])
    }

    func testPartialEdgeUsesCoverageAsAlpha() throws {
        // One-pixel diameter gives a soft edge that can be checked directly.
        let w = 10
        let h = 10
        var image = solidRaster(width: w, height: h, rgba: [0, 0, 0, 255])
        let stroke = BrushStroke(points: [CGPoint(x: 0.5, y: 0.5)], width: 0.1)
        let plan = try InpaintProcessor.plan(
            image: solidRaster(width: w, height: h, rgba: [0, 0, 0, 255]),
            strokes: [stroke]
        )
        let edit = InpaintEdit(patch: solidPatch(rgba: [255, 255, 255, 255]), region: plan.region, strokes: [stroke])
        InpaintProcessor.apply(edit, to: &image)
        let coverage = plan.fullMask
        for index in 0..<(w * h) {
            let alpha = Int(coverage.pixels[index])
            // Prediction is white, source is black, so output is alpha.
            XCTAssertEqual(Int(image.pixels[index * 4]), alpha)
        }
    }

    func testHistoryUndoRedoAndBranchDiscard() throws {
        let a = try edit(
            stroke: BrushStroke(points: [CGPoint(x: 0.5, y: 0.5)], width: 0.2),
            patch: solidPatch(rgba: [100, 100, 100, 255])
        )
        let b = try edit(
            stroke: BrushStroke(points: [CGPoint(x: 0.4, y: 0.5)], width: 0.2),
            patch: solidPatch(rgba: [200, 200, 200, 255])
        )
        var history = EditHistory()
        XCTAssertFalse(history.canUndo)
        XCTAssertFalse(history.canRedo)
        XCTAssertFalse(history.commit(a))
        XCTAssertEqual(history.applied, 1)
        XCTAssertTrue(history.canUndo)
        XCTAssertFalse(history.canRedo)
        XCTAssertTrue(history.undo())
        XCTAssertEqual(history.applied, 0)
        XCTAssertTrue(history.canRedo)
        XCTAssertTrue(history.redo())
        XCTAssertEqual(history.applied, 1)
        XCTAssertTrue(history.undo())
        XCTAssertTrue(history.commit(b), "new work after undo must discard redo branch")
        XCTAssertEqual(history.edits.count, 1)
        XCTAssertEqual(history.edits.first?.patch, b.patch)
        XCTAssertFalse(history.canRedo)
    }

    func testRebuildReplaysStoredPatchesOverOriginal() throws {
        let original = solidRaster(width: 120, height: 80, rgba: [10, 20, 30, 255])
        let strokeA = BrushStroke(points: [CGPoint(x: 0.4, y: 0.5)], width: 0.15)
        let strokeB = BrushStroke(points: [CGPoint(x: 0.6, y: 0.5)], width: 0.15)
        let a = InpaintEdit(
            patch: solidPatch(rgba: [100, 110, 120, 255]),
            region: CropRegion.make(
                maskBounds: try XCTUnwrap(MaskRasterizer.rasterize(strokes: [strokeA], width: 120, height: 80).bounds),
                imageWidth: 120,
                imageHeight: 80
            ),
            strokes: [strokeA]
        )
        let b = InpaintEdit(
            patch: solidPatch(rgba: [200, 190, 180, 255]),
            region: CropRegion.make(
                maskBounds: try XCTUnwrap(MaskRasterizer.rasterize(strokes: [strokeB], width: 120, height: 80).bounds),
                imageWidth: 120,
                imageHeight: 80
            ),
            strokes: [strokeB]
        )
        let both = InpaintProcessor.rebuild(original: original, edits: [a, b], count: 2)
        var incremental = original
        InpaintProcessor.apply(a, to: &incremental)
        InpaintProcessor.apply(b, to: &incremental)
        XCTAssertEqual(both, incremental)
        let undone = InpaintProcessor.rebuild(original: original, edits: [a, b], count: 1)
        XCTAssertEqual(undone, {
            var onlyA = original
            InpaintProcessor.apply(a, to: &onlyA)
            return onlyA
        }())
        XCTAssertEqual(InpaintProcessor.rebuild(original: original, edits: [a, b], count: 0), original)
    }
}
