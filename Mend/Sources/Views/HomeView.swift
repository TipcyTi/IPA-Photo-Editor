import PhotosUI
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var editor: EditorViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        let importing = editor.isImporting
        return VStack(alignment: .leading, spacing: 0) {
            Text("MEND")
                .font(.system(size: 19, weight: .heavy))
                .tracking(4.0)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 12)

            Spacer(minLength: 16)

            HStack {
                Spacer(minLength: 0)
                PhotosPicker(
                    selection: $pickerItem,
                    matching: .images,
                    preferredItemEncoding: .current
                ) {
                    VStack(spacing: 25) {
                        ImportArtwork(isLoading: importing)
                        Text("选择照片")
                            .font(.system(size: 16, weight: .semibold))
                            .tracking(1.5)
                            .foregroundStyle(Theme.ink)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled(importing)
                .accessibilityLabel(importing ? "正在读取照片" : "选择照片")
                .accessibilityIdentifier("choosePhoto")
                Spacer(minLength: 0)
            }

            Spacer(minLength: 16)

            HStack(spacing: 10) {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(width: 28, height: 0.8)
                Text("LaMa  ·  800 × 800  ·  ON-DEVICE")
                    .font(.system(size: 9.5, weight: .semibold))
                    .tracking(1.45)
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: 0)
            }
            .padding(.bottom, 9)
        }
        .padding(.horizontal, 26)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: pickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await editor.importPhoto(from: newItem)
                pickerItem = nil
            }
        }
    }
}

private struct ImportArtwork: View {
    let isLoading: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                Color(white: 0.082)
                LinearGradient(
                    colors: [.white.opacity(0.10), .clear],
                    startPoint: .topLeading,
                    endPoint: .center
                )
                Circle()
                    .fill(Color.white.opacity(0.055))
                    .frame(width: 174, height: 174)
                    .blur(radius: 14)
                    .offset(x: 60, y: -92)
                Image(systemName: "photo")
                    .font(.system(size: 66, weight: .ultraLight))
                    .foregroundStyle(Color.white.opacity(0.86))
                    .offset(y: -4)
                if isLoading {
                    Color.black.opacity(0.38)
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.1)
                }
            }
            .frame(width: 208, height: 250)
            .clipShape(RoundedRectangle(cornerRadius: 31, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 31, style: .continuous)
                    .stroke(Color.white.opacity(0.09), lineWidth: 0.8)
            )

            ZStack {
                Circle()
                    .fill(Color(white: 0.965))
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color(white: 0.075))
            }
            .frame(width: 48, height: 48)
            .shadow(color: .black.opacity(0.24), radius: 12, x: 0, y: 6)
            .offset(x: 13, y: 13)
        }
        .frame(width: 235, height: 274)
        .shadow(
            color: .black.opacity(colorScheme == .dark ? 0.42 : 0.20),
            radius: colorScheme == .dark ? 26 : 23,
            x: 0,
            y: colorScheme == .dark ? 16 : 13
        )
    }
}
