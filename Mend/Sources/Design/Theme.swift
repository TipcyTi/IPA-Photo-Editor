import SwiftUI
import UIKit

/// The entire application chrome is built from neutral, equal-channel gray.
/// Every chrome color has a light and dark value; photos themselves retain
/// their original colors.
enum Theme {
    private static func adaptive(light: CGFloat, dark: CGFloat) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(white: traits.userInterfaceStyle == .dark ? dark : light, alpha: 1)
        })
    }

    static let background = adaptive(light: 0.949, dark: 0.047)
    static let surface = adaptive(light: 1.0, dark: 0.088)
    static let canvas = adaptive(light: 0.902, dark: 0.027)
    static let field = adaptive(light: 0.945, dark: 0.122)
    static let ink = adaptive(light: 0.055, dark: 0.961)
    static let muted = adaptive(light: 0.42, dark: 0.66)
    static let hairline = adaptive(light: 0.86, dark: 0.165)
}

struct PressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.13), value: configuration.isPressed)
    }
}

