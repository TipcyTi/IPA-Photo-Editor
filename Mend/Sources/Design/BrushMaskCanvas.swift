import SwiftUI

/// Live mask preview. The dark rim and white fill are both neutral gray.
/// Widths use the same normalized brush diameter as the rasterizer.
struct BrushMaskCanvas: View {
    let strokes: [BrushStroke]
    let activeStroke: BrushStroke?

    var body: some View {
        Canvas { context, size in
            var all = strokes
            if let activeStroke { all.append(activeStroke) }
            for stroke in all where !stroke.points.isEmpty {
                let outerWidth = max(1, stroke.width * size.width)
                let innerWidth = max(1, outerWidth - 3)
                if stroke.points.count == 1 {
                    let center = CGPoint(
                        x: stroke.points[0].x * size.width,
                        y: stroke.points[0].y * size.height
                    )
                    let outer = CGRect(
                        x: center.x - outerWidth / 2,
                        y: center.y - outerWidth / 2,
                        width: outerWidth,
                        height: outerWidth
                    )
                    let inner = outer.insetBy(dx: 1.5, dy: 1.5)
                    context.fill(Path(ellipseIn: outer), with: .color(.black.opacity(0.42)))
                    if inner.width > 0 {
                        context.fill(Path(ellipseIn: inner), with: .color(.white.opacity(0.64)))
                    }
                } else {
                    var path = Path()
                    path.move(to: CGPoint(
                        x: stroke.points[0].x * size.width,
                        y: stroke.points[0].y * size.height
                    ))
                    for point in stroke.points.dropFirst() {
                        path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
                    }
                    context.stroke(
                        path,
                        with: .color(.black.opacity(0.42)),
                        style: StrokeStyle(lineWidth: outerWidth, lineCap: .round, lineJoin: .round)
                    )
                    context.stroke(
                        path,
                        with: .color(.white.opacity(0.64)),
                        style: StrokeStyle(lineWidth: innerWidth, lineCap: .round, lineJoin: .round)
                    )
                }
            }
        }
        .accessibilityHidden(true)
    }
}

