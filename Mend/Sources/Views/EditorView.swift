import PhotosUI
import SwiftUI
import UIKit

struct EditorView: View {
    @EnvironmentObject private var editor: EditorViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pickerItem: PhotosPickerItem?
    @State private var showDiscardDialog = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar
                    .frame(height: 54)
                    .padding(.horizontal, 16)

                if let image = editor.displayCGImage {
                    PhotoCanvas(image: image)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, 8)
                        .padding(.top, 4)
                        .padding(.bottom, 10)
                } else {
                    Spacer(minLength: 0)
                }

                bottomDock
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
            }

            if showDiscardDialog {
                discardDialog
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(2)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: showDiscardDialog)
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await editor.importPhoto(from: newItem)
                pickerItem = nil
            }
        }
        .alert(item: $editor.alert) { alert in
            if alert.offersSettings {
                return Alert(
                    title: Text(alert.title),
                    message: Text(alert.message),
                    primaryButton: .default(Text("设置")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            }
            return Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("好"))
            )
        }
    }

    private var topBar: some View {
        let importing = editor.isImporting
        let editing = editor.canEdit
        return HStack(spacing: 0) {
            ToolButton(
                systemName: "xmark",
                label: "关闭",
                identifier: "closeButton",
                enabled: editor.canClose
            ) {
                if editor.hasUnsavedWork {
                    showDiscardDialog = true
                } else {
                    editor.closeDocument()
                }
            }

            Spacer(minLength: 8)

            if editor.canCompare {
                CompareToggle(showingOriginal: $editor.isPeekingOriginal)
                    .transition(.opacity)
            } else {
                Text("MEND")
                    .font(.system(size: 15, weight: .heavy))
                    .tracking(3.2)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer(minLength: 8)

            PhotosPicker(
                selection: $pickerItem,
                matching: .images,
                preferredItemEncoding: .current
            ) {
                ZStack {
                    Circle().fill(Theme.field)
                    Circle().stroke(Theme.hairline, lineWidth: 0.7)
                    if importing {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Theme.ink)
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 15.5, weight: .medium))
                            .foregroundStyle(editing ? Theme.ink : Theme.muted.opacity(0.42))
                    }
                }
                .frame(width: 46, height: 46)
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(!editing)
            .accessibilityLabel("更换照片")
            .accessibilityIdentifier("replacePhoto")
        }
    }

    private var bottomDock: some View {
        VStack(spacing: 13) {
            BrushControl(size: $editor.brushSize, enabled: editor.canPaint)

            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 0.7)

            HStack(spacing: 0) {
                HStack(spacing: 8) {
                    ToolButton(
                        systemName: "arrow.uturn.backward",
                        label: "撤销",
                        identifier: "undoButton",
                        enabled: editor.canUndo,
                        action: editor.undo
                    )
                    ToolButton(
                        systemName: "arrow.uturn.forward",
                        label: "重做",
                        identifier: "redoButton",
                        enabled: editor.canRedo,
                        action: editor.redo
                    )
                }

                Spacer(minLength: 6)

                RepairButton(
                    enabled: editor.canRepair,
                    isProcessing: editor.isProcessing,
                    action: editor.repair
                )

                Spacer(minLength: 6)

                SaveButton(
                    enabled: editor.canSave,
                    isSaving: editor.isSaving,
                    isSaved: editor.isSaved,
                    action: editor.saveToPhotos
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Theme.surface)
                .shadow(
                    color: .black.opacity(colorScheme == .dark ? 0.0 : 0.075),
                    radius: 22,
                    x: 0,
                    y: 8
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 0.7)
        )
    }

    private var discardDialog: some View {
        ZStack {
            Color.black.opacity(0.44)
                .ignoresSafeArea()
                .onTapGesture { showDiscardDialog = false }

            VStack(spacing: 0) {
                VStack(spacing: 9) {
                    Text("放弃更改？")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("尚未保存的修补将被丢弃。")
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 22)
                .padding(.top, 24)
                .padding(.bottom, 21)

                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 0.7)

                HStack(spacing: 0) {
                    Button {
                        showDiscardDialog = false
                    } label: {
                        Text("继续编辑")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 51)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(width: 0.7, height: 51)

                    Button {
                        showDiscardDialog = false
                        editor.closeDocument()
                    } label: {
                        Text("放弃")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 51)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("discardButton")
                }
            }
            .frame(maxWidth: 296)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: .black.opacity(0.24), radius: 28, x: 0, y: 14)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 0.8)
            )
            .padding(.horizontal, 32)
        }
    }
}
