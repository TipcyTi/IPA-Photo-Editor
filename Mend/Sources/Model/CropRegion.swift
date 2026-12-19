import CoreGraphics
import Foundation

/// Square context window in working-image pixel coordinates. Origins are
/// allowed outside the image only when a painted region is wider or taller
/// than the photograph's short side. The resampler then extends edge pixels
/// into the padding, rather than distorting the photograph to fit the model.
struct CropRegion: Equatable, Sendable {
    let originX: Double
    let originY: Double
    let side: Double

    static let preferredSide = 800.0

    static func make(maskBounds: PixelBounds, imageWidth: Int, imageHeight: Int) -> CropRegion {
        let w = Double(imageWidth)
        let h = Double(imageHeight)
        let boundsW = Double(maskBounds.width)
        let boundsH = Double(maskBounds.height)
        let largest = max(boundsW, boundsH)
        let margin = largest * 0.6 + 32
        let natural = max(preferredSide, largest + margin * 2)
        let shortSide = min(w, h)

        // Whenever the trace fits inside the short dimension, prefer an
        // in-image window with as much real context as possible.
        var side = largest <= shortSide ? min(natural, shortSide) : natural
        side = max(side, largest)
        side = max(1, ceil(side))

        let centerX = Double(maskBounds.minX) + boundsW / 2
        let centerY = Double(maskBounds.minY) + boundsH / 2
        var x = centerX - side / 2
        var y = centerY - side / 2

        if w >= side {
            x = min(max(0, x), w - side)
        }
        if h >= side {
            y = min(max(0, y), h - side)
        }
        return CropRegion(originX: x, originY: y, side: side)
    }
}

struct EditHistory: @unchecked Sendable {
    private(set) var edits: [InpaintEdit] = []
    private(set) var applied = 0

    var canUndo: Bool { applied > 0 }
    var canRedo: Bool { applied < edits.count }

    /// Returns true if committing this edit discarded a redo branch.
    @discardableResult
    mutating func commit(_ edit: InpaintEdit) -> Bool {
        let discardedBranch = applied < edits.count
        if discardedBranch {
            edits.removeSubrange(applied..<edits.count)
        }
        edits.append(edit)
        applied = edits.count
        return discardedBranch
    }

    @discardableResult
    mutating func undo() -> Bool {
        guard applied > 0 else { return false }
        applied -= 1
        return true
    }

    @discardableResult
    mutating func redo() -> Bool {
        guard applied < edits.count else { return false }
        applied += 1
        return true
    }

    mutating func reset() {
        edits.removeAll(keepingCapacity: false)
        applied = 0
    }
}

