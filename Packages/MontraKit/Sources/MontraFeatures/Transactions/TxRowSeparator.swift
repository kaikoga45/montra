import MontraDesignSystem
import SwiftUI

// MARK: - TxRowSeparator

/// Explicit 1pt row separator matching the design metadata's `Separator` frames (361×1 in
/// the 393pt mock). A native SwiftUI `Divider` renders as a 0.33pt device-pixel hairline at
/// 3x, so grouped rows use this solid hairline instead. It spans its container's width:
/// full-bleed inside grouped cards, or inset by the caller where metadata specifies.
struct TxRowSeparator: View {
    var body: some View {
        Rectangle()
            .fill(MontraColor.separator)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
