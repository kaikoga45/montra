import SwiftUI

// MARK: - MontraPressableButtonStyle

/// Shared press feedback for custom Montra buttons; disabled visuals are owned by each button.
struct MontraPressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.65 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
