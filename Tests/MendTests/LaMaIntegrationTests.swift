import CoreGraphics
import XCTest
@testable import Mend

final class LaMaIntegrationTests: XCTestCase {
    private func modelBundle() -> Bundle {
        if Bundle.main.url(forResource: "LaMa", withExtension: "mlmodelc") != nil {
            return .main
        }
        return Bundle(for: LaMaIntegrationTests.self)
    }

    func testCompiledModelIsBundledInTheApp() {
        let url = modelBundle().url(forResource: "LaMa", withExtension: "mlmodelc")
        XCTAssertNotNil(url, "LaMa.mlmodelc must be compiled into the app bundle")
        if let url {
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        }
    }

    func testBundledModelPredictsAndOnlyPaintedRegionChanges() throws {
        XCTAssertNotNil(modelBundle().url(forResource: "LaMa", withExtension: "mlmodelc"))

        // A self-contained synthetic photograph: neutral sky gradient, dark
        // hills and a small dark object to remove. No asset downloads needed.
        let w = 240
        let h = 180
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                var r = 0.0, g = 0.0, b = 0.0
                let t = Double(y) / Double(h - 1)
                if y < 112 {
                    let sky = 172.0 - 50.0 * t
                    r = sky
                    g = sky
                    b = sky
                } else {
                    let ground = 74.0 + 20.0 * sin(Double(x) * 0.035)
                    r = ground - 4
                    g = ground
                    b = ground + 2
                }
                // A darker rounded object at the center, to be painted out.
                let dx = Double(x) - 135
                let dy = Double(y) - 105
                if dx * dx / 15.0 / 15.0 + dy * dy / 20.0 / 20.0 < 1 {
                    r = 24
                    g = 25
                    b = 25
                }
                let p = (y * w + x) * 4
                pixels[p] = UInt8(max(0, min(255, r.rounded())))
                pixels[p + 1] = UInt8(max(0, min(255, g.rounded())))
                pixels[p + 2] = UInt8(max(0, min(255, b.rounded())))
            }
        }
        let original = RasterImage(width: w, height: h, pixels: pixels)
        let stroke = BrushStroke(
            points: [
                CGPoint(x: 0.565, y: 0.57),
                CGPoint(x: 0.565, y: 0.60)
            ],
            width: 0.19
        )
        let worker = Inpainter(bundle: modelBundle())
        let started = CFAbsoluteTimeGetCurrent()
        let edit = try worker.makeEdit(image: original, strokes: [stroke])
        let elapsed = CFAbsoluteTimeGetCurrent() - started
        print("MEND_MODEL_INFERENCE_SECONDS=\(String(format: "%.3f", elapsed))")
        XCTAssertEqual(edit.patch.width, 800)
        XCTAssertEqual(edit.patch.height, 800)
        XCTAssertGreaterThan(elapsed, 0.001)

        var edited = original
        InpaintProcessor.apply(edit, to: &edited)
        let mask = MaskRasterizer.rasterize(strokes: [stroke], width: w, height: h)
        var interiorCount = 0
        var changedInterior = 0
        var totalAbsDifference = 0.0
        for index in 0..<(w * h) {
            let a = mask.pixels[index]
            let p = index * 4
            if a == 0 {
                XCTAssertEqual(Array(edited.pixels[p..<p + 4]), Array(original.pixels[p..<p + 4]))
            }
            if a == 255 {
                interiorCount += 1
                let d0 = abs(Int(edited.pixels[p]) - Int(original.pixels[p]))
                let d1 = abs(Int(edited.pixels[p + 1]) - Int(original.pixels[p + 1]))
                let d2 = abs(Int(edited.pixels[p + 2]) - Int(original.pixels[p + 2]))
                if d0 + d1 + d2 > 0 { changedInterior += 1 }
                totalAbsDifference += Double(d0 + d1 + d2) / 3.0
            }
        }
        XCTAssertGreaterThan(interiorCount, 1000)
        XCTAssertGreaterThan(changedInterior, 100, "LaMa should synthesize new pixels inside the mask")
        let meanDifference = totalAbsDifference / Double(interiorCount)
        print(String(format: "MEND_MODEL_MEAN_ABS_DIFF=%.2f changed=%d/%d", meanDifference, changedInterior, interiorCount))
        XCTAssertGreaterThan(meanDifference, 0.25)
        // Real output should not be a constant or alpha-only placeholder.
        let centerPatchPixel = (400 * 800 + 400) * 4
        XCTAssertTrue(edit.patch.pixels[centerPatchPixel..<centerPatchPixel + 3].contains { $0 > 0 })
    }
}
