import CoreGraphics
import Foundation
import PhotosUI
import SwiftUI
import UIKit

struct EditorAlert: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
    var offersSettings = false
}

@MainActor
final class EditorViewModel: ObservableObject {
    @Published private(set) var originalCGImage: CGImage?
    @Published private(set) var currentCGImage: CGImage?
    @Published private(set) var strokes: [BrushStroke] = []
    @Published private(set) var activeStroke: BrushStroke?
    @Published private(set) var isImporting = false
    @Published private(set) var isProcessing = false
    @Published private(set) var isSaving = false
    @Published var isPeekingOriginal = false
    @Published var brushSize: CGFloat = 44
    @Published var alert: EditorAlert?

    private var originalRaster: RasterImage?
    private var currentRaster: RasterImage?
    private var history = EditHistory()
    // Revision index at which the current branch was last written to Photos.
    // A freshly imported photo starts clean at revision zero.
    private var savedRevision: Int? = nil
    private let inpainter = Inpainter()

    var hasDocument: Bool { originalRaster != nil }
    var appliedCount: Int { history.applied }
    var hasResult: Bool { history.applied > 0 }
    var isSaved: Bool { history.applied > 0 && savedRevision == history.applied }
    var hasUnsavedWork: Bool {
        history.applied != savedRevision || !strokes.isEmpty || activeStroke != nil
    }
    var canEdit: Bool { hasDocument && !isImporting && !isProcessing && !isSaving }
    var canPaint: Bool { canEdit }
    var canRepair: Bool { canEdit && activeStroke == nil && !strokes.isEmpty }
    var canUndo: Bool { canEdit && activeStroke == nil && (!strokes.isEmpty || history.canUndo) }
    var canRedo: Bool { canEdit && activeStroke == nil && strokes.isEmpty && history.canRedo }
    var canCompare: Bool { canEdit && activeStroke == nil && strokes.isEmpty && history.applied > 0 }
    var canSave: Bool { canEdit && history.applied > 0 && !isSaved }
    var canClose: Bool { !isImporting && !isProcessing && !isSaving }

    var displayCGImage: CGImage? {
        isPeekingOriginal ? originalCGImage : currentCGImage
    }

    // MARK: - Loading and leaving a document

    func importPhoto(from item: PhotosPickerItem) async {
        guard !isImporting, !isProcessing, !isSaving else { return }
        isImporting = true
        defer { isImporting = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self), !data.isEmpty else {
                throw ImageCodecError.unsupportedImage
            }
            let raster = try await Task.detached(priority: .userInitiated) {
                try ImageCodec.decode(data)
            }.value
            install(raster)
        } catch {
            alert = EditorAlert(title: "无法打开照片", message: "请选择可读取的照片后重试。")
        }
    }

    private func install(_ raster: RasterImage) {
        guard let display = raster.makeCGImage() else {
            alert = EditorAlert(title: "无法打开照片", message: "请选择其他照片后重试。")
            return
        }
        originalRaster = raster
        currentRaster = raster
        originalCGImage = display
        currentCGImage = display
        history.reset()
        savedRevision = 0
        strokes = []
        activeStroke = nil
        isPeekingOriginal = false
    }

    func closeDocument() {
        guard canClose else { return }
        originalRaster = nil
        currentRaster = nil
        originalCGImage = nil
        currentCGImage = nil
        history.reset()
        savedRevision = nil
        strokes = []
        activeStroke = nil
        isPeekingOriginal = false
    }

    // MARK: - Freehand mask

    func beginStroke(at point: CGPoint, displayedWidth: CGFloat) {
        guard canPaint, displayedWidth > 0 else { return }
        isPeekingOriginal = false
        let widthFraction = max(0.002, brushSize / displayedWidth)
        activeStroke = BrushStroke(points: [normalized(point)], width: widthFraction)
    }

    func appendStroke(_ point: CGPoint) {
        guard canPaint, var stroke = activeStroke else { return }
        let next = normalized(point)
        if let last = stroke.points.last {
            let dx = next.x - last.x
            let dy = next.y - last.y
            if dx * dx + dy * dy < 0.000004 { return }
        }
        stroke.points.append(next)
        activeStroke = stroke
    }

    func endStroke() {
        guard canPaint, let stroke = activeStroke else { return }
        if !stroke.points.isEmpty {
            strokes.append(stroke)
        }
        activeStroke = nil
    }

    private func normalized(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(1, max(0, point.x)), y: min(1, max(0, point.y)))
    }

    // MARK: - History

    func undo() {
        guard canUndo else { return }
        isPeekingOriginal = false
        if !strokes.isEmpty {
            strokes.removeLast()
            return
        }
        guard history.undo() else { return }
        rebuildDisplayedResult()
    }

    func redo() {
        guard canRedo, history.redo() else { return }
        isPeekingOriginal = false
        rebuildDisplayedResult()
    }

    private func rebuildDisplayedResult() {
        guard let originalRaster else { return }
        let rebuilt = InpaintProcessor.rebuild(
            original: originalRaster,
            edits: history.edits,
            count: history.applied
        )
        currentRaster = rebuilt
        currentCGImage = rebuilt.makeCGImage()
    }

    // MARK: - Local inpainting

    func repair() {
        guard canRepair, let base = currentRaster else { return }
        let pendingStrokes = strokes
        let worker = inpainter
        isProcessing = true
        isPeekingOriginal = false
        alert = nil

        Task {
            do {
                let edit = try await Task.detached(priority: .userInitiated) {
                    try worker.makeEdit(image: base, strokes: pendingStrokes)
                }.value
                finish(edit)
            } catch {
                isProcessing = false
                alert = EditorAlert(
                    title: "修补未完成",
                    message: (error as? LocalizedError)?.errorDescription ?? "请重试。"
                )
            }
        }
    }

    private func finish(_ edit: InpaintEdit) {
        let discardedBranch = history.commit(edit)
        if discardedBranch {
            // The saved index may now refer to a different prediction.
            savedRevision = nil
        }
        if var updated = currentRaster {
            InpaintProcessor.apply(edit, to: &updated)
            currentRaster = updated
            currentCGImage = updated.makeCGImage()
        }
        strokes = []
        activeStroke = nil
        isProcessing = false
        isPeekingOriginal = false
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    // MARK: - Saving

    func saveToPhotos() {
        guard canSave, let raster = currentRaster else { return }
        let revision = history.applied
        isSaving = true
        alert = nil
        Task {
            do {
                try await PhotoSaver.save(raster)
                savedRevision = revision
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                let offersSettings: Bool
                if case PhotoSaveError.accessDenied = error {
                    offersSettings = true
                } else {
                    offersSettings = false
                }
                alert = EditorAlert(
                    title: "无法保存",
                    message: (error as? LocalizedError)?.errorDescription ?? "请重试。",
                    offersSettings: offersSettings
                )
            }
            isSaving = false
        }
    }
}

#if DEBUG
extension EditorViewModel {
    /// Simulator-only visual test hook. Release builds do not compile this.
    func importFixture(at url: URL) async {
        guard let data = try? Data(contentsOf: url) else {
            alert = EditorAlert(title: "无法打开测试照片", message: "Fixture file is missing.")
            return
        }
        await importFixture(data: data)
    }

    func importFixture(data: Data) async {
        guard !hasDocument, !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        do {
            let raster = try await Task.detached(priority: .userInitiated) {
                try ImageCodec.decode(data)
            }.value
            install(raster)
        } catch {
            alert = EditorAlert(title: "无法打开测试照片", message: String(describing: error))
        }
    }
}
#endif
