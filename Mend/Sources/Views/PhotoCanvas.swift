import SwiftUI

struct PhotoCanvas: View {
    @EnvironmentObject private var editor: EditorViewModel
    let image: CGImage

    var body: some View {
        GeometryReader { geometry in
            let available = CGSize(
                width: max(1, geometry.size.width - 20),
                height: max(1, geometry.size.height - 12)
            )
            let scale = min(
                available.width / CGFloat(image.width),
                available.height / CGFloat(image.height)
            )
            let fitted = CGSize(
                width: max(1, CGFloat(image.width) * scale),
                height: max(1, CGFloat(image.height) * scale)
            )

            ZStack {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: fitted.width, height: fitted.height)

                if !editor.isPeekingOriginal || editor.canPaint {
                    BrushMaskCanvas(
                        strokes: editor.isPeekingOriginal ? [] : editor.strokes,
                        activeStroke: editor.isPeekingOriginal ? nil : editor.activeStroke
                    )
                    .frame(width: fitted.width, height: fitted.height)
                    .contentShape(Rectangle())
                    .gesture(maskGesture(size: fitted), including: editor.canPaint ? .all : .none)
                    .accessibilityLabel("涂抹蒙版")
                    .accessibilityHint("在照片上拖动，涂抹要修补的区域")
                    .accessibilityIdentifier("maskCanvas")
                }
            }
            .frame(width: fitted.width, height: fitted.height)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Theme.ink.opacity(0.07), lineWidth: 0.7)
            )
            .shadow(color: .black.opacity(0.24), radius: 24, x: 0, y: 12)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
    }

    private func maskGesture(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard size.width > 0, size.height > 0 else { return }
                let point = CGPoint(x: value.location.x / size.width, y: value.location.y / size.height)
                if editor.activeStroke == nil {
                    editor.beginStroke(at: point, displayedWidth: size.width)
                } else {
                    editor.appendStroke(point)
                }
            }
            .onEnded { _ in
                editor.endStroke()
            }
    }
}

