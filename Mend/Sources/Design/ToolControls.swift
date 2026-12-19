import SwiftUI

struct ToolButton: View {
    let systemName: String
    let label: String
    let identifier: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15.5, weight: .medium))
                .foregroundStyle(enabled ? Theme.ink : Theme.muted.opacity(0.42))
                .frame(width: 46, height: 46)
                .background(Circle().fill(Theme.field))
                .overlay(Circle().stroke(Theme.hairline, lineWidth: 0.7))
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

struct BrushControl: View {
    @Binding var size: CGFloat
    let enabled: Bool

    private let range: ClosedRange<CGFloat> = 10...96

    private var previewDiameter: CGFloat {
        let t = (size - range.lowerBound) / (range.upperBound - range.lowerBound)
        return 7 + t * 27
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Theme.hairline, lineWidth: 0.8)
                    .frame(width: 48, height: 48)
                Circle()
                    .fill(Theme.ink)
                    .frame(width: previewDiameter, height: previewDiameter)
                    .animation(.easeOut(duration: 0.12), value: size)
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)

            Slider(value: $size, in: range)
                .tint(Theme.ink)
                .accessibilityLabel("笔刷大小")
                .accessibilityValue("\(Int(size)) 点")
                .accessibilityIdentifier("brushSlider")
        }
        .opacity(enabled ? 1 : 0.42)
        .disabled(!enabled)
    }
}

struct RepairButton: View {
    let enabled: Bool
    let isProcessing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isProcessing {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Theme.background)
                } else {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 15, weight: .semibold))
                }
                Text(isProcessing ? "修补中" : "修补")
                    .font(.system(size: 15, weight: .semibold))
                    .tracking(1.1)
            }
            .foregroundStyle(enabled || isProcessing ? Theme.background : Theme.muted)
            .frame(width: 132, height: 52)
            .background(Capsule().fill(enabled || isProcessing ? Theme.ink : Theme.field))
            .overlay(
                Capsule().stroke(enabled || isProcessing ? Color.clear : Theme.hairline, lineWidth: 0.7)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!enabled)
        .accessibilityLabel(isProcessing ? "本地修补中" : "修补")
        .accessibilityIdentifier("repairButton")
    }
}

struct SaveButton: View {
    let enabled: Bool
    let isSaving: Bool
    let isSaved: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Theme.field)
                    .frame(width: 46, height: 46)
                    .overlay(Circle().stroke(Theme.hairline, lineWidth: 0.7))
                if isSaving {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Theme.ink)
                } else {
                    Image(systemName: isSaved ? "checkmark" : "arrow.down.to.line")
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(enabled || isSaved ? Theme.ink : Theme.muted.opacity(0.42))
                }
            }
            .frame(width: 46, height: 46)
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!enabled && !isSaving)
        .accessibilityLabel(isSaved ? "已保存到相册" : (isSaving ? "正在保存" : "保存到相册"))
        .accessibilityIdentifier("saveButton")
    }
}

struct CompareToggle: View {
    @Binding var showingOriginal: Bool

    var body: some View {
        HStack(spacing: 2) {
            segment(title: "原图", selected: showingOriginal, identifier: "compareOriginal") {
                showingOriginal = true
            }
            segment(title: "结果", selected: !showingOriginal, identifier: "compareResult") {
                showingOriginal = false
            }
        }
        .padding(3)
        .background(Capsule().fill(Theme.field))
        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 0.7))
        .animation(.easeOut(duration: 0.16), value: showingOriginal)
    }

    private func segment(
        title: String,
        selected: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                .tracking(0.8)
                .foregroundStyle(selected ? Theme.ink : Theme.muted)
                .padding(.horizontal, 13)
                .frame(height: 30)
                .background(
                    Capsule()
                        .fill(selected ? Theme.surface : Color.clear)
                        .shadow(color: .black.opacity(selected ? 0.10 : 0), radius: 4, x: 0, y: 1)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

