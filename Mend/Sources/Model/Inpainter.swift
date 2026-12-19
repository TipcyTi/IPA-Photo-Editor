import CoreML
import CoreVideo
import Foundation

/// Thin synchronous wrapper around the bundled, already-compiled Core ML
/// model. The caller invokes it away from the main actor.
final class Inpainter: @unchecked Sendable {
    private let bundle: Bundle
    private let lock = NSLock()
    private var model: MLModel?

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    /// The conversion was verified with `.all`; the upstream model card
    /// warns that changing compute units can alter fp16 numerics.
    private func loadedModel() throws -> MLModel {
        lock.lock()
        defer { lock.unlock() }
        if let model { return model }
        guard let url = bundle.url(forResource: "LaMa", withExtension: "mlmodelc") else {
            throw InpaintError.missingModel
        }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        let loaded = try MLModel(contentsOf: url, configuration: configuration)
        model = loaded
        return loaded
    }

    func makeEdit(image: RasterImage, strokes: [BrushStroke]) throws -> InpaintEdit {
        let plan = try InpaintProcessor.plan(image: image, strokes: strokes)
        let imageBuffer = try PixelBufferFactory.imageBuffer(from: image, region: plan.region)
        let maskBuffer = try PixelBufferFactory.maskBuffer(from: plan.modelMask)

        let input = try MLDictionaryFeatureProvider(dictionary: [
            "image": MLFeatureValue(pixelBuffer: imageBuffer),
            "mask": MLFeatureValue(pixelBuffer: maskBuffer)
        ])
        let prediction: MLFeatureProvider
        do {
            prediction = try loadedModel().prediction(from: input)
        } catch {
            #if DEBUG
            print("MEND_LAMA_INFERENCE_ERROR=\(error)")
            #endif
            throw InpaintError.predictionFailed
        }
        guard let output = prediction.featureValue(for: "output")?.imageBufferValue else {
            throw InpaintError.invalidOutput
        }
        let patch = try RasterImage(cvPixelBuffer: output)
        guard patch.width == PixelBufferFactory.modelSide, patch.height == PixelBufferFactory.modelSide else {
            throw InpaintError.unexpectedOutputSize(patch.width, patch.height)
        }
        return InpaintEdit(patch: patch, region: plan.region, strokes: strokes)
    }
}
