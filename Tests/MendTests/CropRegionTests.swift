import XCTest
@testable import Mend

final class CropRegionTests: XCTestCase {
    func testOrdinaryMaskGetsSquareContextAndStaysInsidePhoto() {
        let bounds = PixelBounds(minX: 1400, minY: 900, maxX: 1499, maxY: 979)
        let region = CropRegion.make(maskBounds: bounds, imageWidth: 3000, imageHeight: 2000)
        XCTAssertEqual(region.side, 800)
        XCTAssertEqual(region.originX, 1050)
        XCTAssertEqual(region.originY, 540)
        XCTAssertGreaterThanOrEqual(region.originX, 0)
        XCTAssertLessThanOrEqual(region.originX + region.side, 3000)
        XCTAssertGreaterThanOrEqual(region.originY, 0)
        XCTAssertLessThanOrEqual(region.originY + region.side, 2000)
    }

    func testContextNearPhotoEdgeIsClampedNotPadded() {
        let bounds = PixelBounds(minX: 0, minY: 1950, maxX: 49, maxY: 1999)
        let region = CropRegion.make(maskBounds: bounds, imageWidth: 3000, imageHeight: 2000)
        XCTAssertEqual(region.side, 800)
        XCTAssertEqual(region.originX, 0)
        XCTAssertEqual(region.originY, 1200)
        XCTAssertEqual(region.originX + region.side, 800)
        XCTAssertEqual(region.originY + region.side, 2000)
    }

    func testLargeMaskReceivesMoreContext() {
        let bounds = PixelBounds(minX: 500, minY: 700, maxX: 1199, maxY: 849)
        let region = CropRegion.make(maskBounds: bounds, imageWidth: 3000, imageHeight: 2000)
        XCTAssertGreaterThan(region.side, 800)
        XCTAssertLessThanOrEqual(region.side, 2000)
        // Covers the complete painted bounds.
        XCTAssertLessThanOrEqual(region.originX, Double(bounds.minX))
        XCTAssertGreaterThanOrEqual(region.originX + region.side, Double(bounds.maxX + 1))
        XCTAssertLessThanOrEqual(region.originY, Double(bounds.minY))
        XCTAssertGreaterThanOrEqual(region.originY + region.side, Double(bounds.maxY + 1))
    }

    func testSmallPhotoUsesWholeShortDimension() {
        let bounds = PixelBounds(minX: 100, minY: 70, maxX: 149, maxY: 119)
        let region = CropRegion.make(maskBounds: bounds, imageWidth: 320, imageHeight: 240)
        XCTAssertEqual(region.side, 240)
        XCTAssertEqual(region.originY, 0)
        XCTAssertGreaterThanOrEqual(region.originX, 0)
        XCTAssertLessThanOrEqual(region.originX + region.side, 320)
        XCTAssertLessThanOrEqual(region.originX, Double(bounds.minX))
        XCTAssertGreaterThanOrEqual(region.originX + region.side, Double(bounds.maxX + 1))
    }

    func testMaskWiderThanShortSideUsesVirtualSquareWithoutDistortion() {
        let bounds = PixelBounds(minX: 40, minY: 150, maxX: 559, maxY: 249)
        let region = CropRegion.make(maskBounds: bounds, imageWidth: 600, imageHeight: 400)
        XCTAssertGreaterThan(region.side, 400)
        XCTAssertLessThanOrEqual(region.originX, Double(bounds.minX))
        XCTAssertGreaterThanOrEqual(region.originX + region.side, Double(bounds.maxX + 1))
        XCTAssertLessThanOrEqual(region.originY, Double(bounds.minY))
        XCTAssertGreaterThanOrEqual(region.originY + region.side, Double(bounds.maxY + 1))
        // The virtual square is centered on the painted bounds on the short axis.
        XCTAssertEqual(region.originY + region.side / 2, 200, accuracy: 1.0)
    }
}

