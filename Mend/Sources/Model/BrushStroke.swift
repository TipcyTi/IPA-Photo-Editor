import CoreGraphics
import Foundation

/// A freehand trajectory in normalized image coordinates. `width` is the
/// brush diameter expressed as a fraction of the image width, so a stroke
/// keeps the same footprint when the working resolution or display scale
/// changes.
struct BrushStroke: Identifiable, Equatable, @unchecked Sendable {
    let id: UUID
    var points: [CGPoint]
    var width: CGFloat

    init(id: UUID = UUID(), points: [CGPoint], width: CGFloat) {
        self.id = id
        self.points = points
        self.width = width
    }
}

