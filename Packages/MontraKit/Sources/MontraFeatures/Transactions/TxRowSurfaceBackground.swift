import MontraDesignSystem
import SwiftUI
import UIKit

// MARK: - TxRoundedCornerShape

/// Rectangle with selectable rounded corners, used for grouped day cards on iOS 16.
struct TxRoundedCornerShape: Shape {
    let corners: UIRectCorner
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// MARK: - TxRowSurfaceBackground

/// Surface background that rounds the top of the first row and the bottom of the last row of a
/// day group so the rows read as one grouped card.
struct TxRowSurfaceBackground: View {
    let isFirst: Bool
    let isLast: Bool

    var body: some View {
        Group {
            if isFirst && isLast {
                RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous)
                    .fill(MontraColor.surface)
            } else if isFirst {
                TxRoundedCornerShape(corners: [.topLeft, .topRight], radius: MontraRadius.card)
                    .fill(MontraColor.surface)
            } else if isLast {
                TxRoundedCornerShape(corners: [.bottomLeft, .bottomRight], radius: MontraRadius.card)
                    .fill(MontraColor.surface)
            } else {
                Rectangle()
                    .fill(MontraColor.surface)
            }
        }
    }
}
