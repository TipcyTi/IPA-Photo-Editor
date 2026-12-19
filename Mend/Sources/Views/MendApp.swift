import SwiftUI

@main
struct MendApp: App {
    @StateObject private var editor = EditorViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(editor)
                .tint(Theme.ink)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var editor: EditorViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if editor.hasDocument {
                EditorView()
                    .transition(.opacity)
            } else {
                HomeView()
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.26), value: editor.hasDocument)
        .task {
            #if DEBUG
            if let path = ProcessInfo.processInfo.environment["MEND_FIXTURE_IMAGE"], !path.isEmpty {
                await editor.importFixture(at: URL(fileURLWithPath: path))
            }
            #endif
        }
    }
}

