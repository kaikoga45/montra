import SwiftUI

// MARK: - TxSheetHeightKey

/// Preference key collecting the natural height of a sheet's scrollable content so the sheet can
/// hug its rows.
struct TxSheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - TxSheetHeaderHeightKey

/// Preference key reporting the rendered `MontraSheetHeader` height so the detent covers the
/// header exactly at every Dynamic Type size (the header grows when its title wraps below the
/// action row at accessibility sizes).
struct TxSheetHeaderHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - TxSheetMetrics

/// Fixed sheet layout metrics used to turn measured content height into a detent height.
enum TxSheetMetrics {
    /// `MontraSheetHeader` row height.
    static let headerHeight: CGFloat = 44
    /// Measured calibration between the hidden natural-height mirror and the custom sheet
    /// detent on the preferred simulator. The native sheet supplies the bottom safe area; this
    /// offset keeps the final content edge on that safe-area boundary instead of leaving a
    /// few extra points of dead space above it (no extra content bottom padding is used).
    static let detentAdjustment: CGFloat = -6.5
}

extension View {
    /// Reports the rendered header height to the sheet's detent calculation.
    func txSheetHeaderHeight() -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: TxSheetHeaderHeightKey.self,
                    value: proxy.size.height
                )
            }
        )
    }

    /// Measures the natural height of a sheet's content outside the ScrollView constraint.
    ///
    /// A hidden mirror of `content` is laid out in the background at the sheet's width with
    /// unconstrained vertical space (`fixedSize`), so its height is always the true content
    /// height regardless of the current detent or scroll viewport, and never sticks to the
    /// ScrollView viewport. Apply this to the outer sheet container and pass the same padded
    /// content that lives inside the ScrollView.
    func txSheetNaturalHeight<Content: View>(
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        background(
            GeometryReader { proxy in
                content()
                    .frame(width: proxy.size.width, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                    .background(
                        GeometryReader { inner in
                            Color.clear.preference(
                                key: TxSheetHeightKey.self,
                                value: proxy.size.width >= 280 ? inner.size.height : 0
                            )
                        }
                    )
            }
        )
    }
}
