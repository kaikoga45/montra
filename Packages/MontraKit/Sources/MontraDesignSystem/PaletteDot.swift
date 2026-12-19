import MontraDomain
import SwiftUI

// MARK: - PaletteDot

/// Small filled circle identifying a palette tone, such as a category color.
public struct PaletteDot: View {
    private let tone: PaletteTone
    private let size: CGFloat

    public init(tone: PaletteTone, size: CGFloat = 10) {
        self.tone = tone
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(MontraColor.color(for: tone))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Previews

#Preview("Palette Dot") {
    MontraPreviewContainer {
        HStack(spacing: MontraSpacing.md) {
            ForEach(PaletteTone.allCases, id: \.self) { tone in
                PaletteDot(tone: tone)
            }
        }
        HStack(spacing: MontraSpacing.md) {
            ForEach(PaletteTone.allCases, id: \.self) { tone in
                PaletteDot(tone: tone, size: 16)
            }
        }
    }
}
