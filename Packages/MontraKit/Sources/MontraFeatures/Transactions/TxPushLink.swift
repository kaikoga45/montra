import SwiftUI

// MARK: - TxPushLink

/// Custom row that pushes a `TxRoute` without List's disclosure chevron.
/// The visible label is decorative for accessibility; an invisible `NavigationLink` overlay
/// receives taps and carries the accessibility label so VoiceOver activates navigation.
struct TxPushLink<Label: View>: View {
    let value: TxRoute
    let accessibilityLabel: String
    @ViewBuilder let label: () -> Label

    var body: some View {
        label()
            .accessibilityHidden(true)
            .overlay {
                NavigationLink(value: value) {
                    Color.clear
                        .contentShape(Rectangle())
                }
                .opacity(0.001)
                .accessibilityLabel(Text(accessibilityLabel))
            }
    }
}
