import SwiftUI

// MARK: - MontraPreviewContainer

/// Shared canvas for component previews: token background, page padding and accent tint.
struct MontraPreviewContainer<Content: View>: View {
    private let background: Color
    private let content: Content

    init(background: Color = MontraColor.background, @ViewBuilder content: () -> Content) {
        self.background = background
        self.content = content()
    }

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: MontraSpacing.md) {
                content
            }
            .padding(MontraSpacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .tint(MontraColor.accent)
    }
}
