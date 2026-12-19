import MontraDomain
import SwiftUI

// MARK: - ProfileAvatar

/// Circular avatar showing the first letter of a name on a palette tone.
public struct ProfileAvatar: View {
    private let initial: String
    private let tone: PaletteTone
    private let size: CGFloat

    public init(initial: String, tone: PaletteTone, size: CGFloat = 36) {
        self.initial = initial
        self.tone = tone
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(MontraColor.color(for: tone))
            Text(displayInitial)
                .font(.system(size: size * (16.0 / 36.0)))
                .foregroundColor(MontraColor.onAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Normalizes any passed text to a single uppercased initial, falling back to "?".
    private var displayInitial: String {
        let trimmed = initial.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "?" }
        return String(first).uppercased()
    }
}

// MARK: - Previews

#Preview("Profile Avatar") {
    MontraPreviewContainer {
        HStack(spacing: MontraSpacing.md) {
            ForEach(PaletteTone.allCases, id: \.self) { tone in
                ProfileAvatar(initial: "Personal", tone: tone)
            }
        }
        HStack(spacing: MontraSpacing.md) {
            ProfileAvatar(initial: "Family", tone: .orange, size: 28)
            ProfileAvatar(initial: "Business", tone: .purple, size: 44)
            ProfileAvatar(initial: "", tone: .pink, size: 56)
        }
    }
}
