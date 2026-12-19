import SwiftUI
import MontraDomain
import MontraLibrary
import MontraDesignSystem

// MARK: - SettingsCurrencySheet

/// Currency picker [30]. IDR applies immediately; switching to USD asks for confirmation [33].
struct SettingsCurrencySheet: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dismiss) private var dismiss
    @State private var isShowingUSDConfirmation = false
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                paddedContent
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .settingsSheetNaturalHeight {
            VStack(spacing: 0) {
                header
                paddedContent
            }
        }
        .onPreferenceChange(SettingsSheetHeightKey.self) { height in
            contentHeight = height
        }
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
        .background(SettingsSheetDetentController(height: sheetHeight).frame(width: 1, height: 1))
        .alert("Use USD Instead?", isPresented: $isShowingUSDConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Use USD") {
                store.setCurrency(.usd)
                dismiss()
            }
        } message: {
            Text("All amounts will be shown in US dollars instead of Indonesian rupiah. Your stored values do not change.")
        }
    }

    // MARK: - Content

    private var header: some View {
        MontraSheetHeader(title: "Currency", onLeading: { dismiss() })
            .padding(.top, SettingsSheetMetrics.headerTopPadding)
    }

    private var paddedContent: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraCard(padding: 0) {
                VStack(spacing: 0) {
                    currencyRow(
                        code: "Rp",
                        title: "IDR",
                        subtitle: "Indonesian Rupiah · Main currency",
                        currency: .idr
                    )
                    SettingsRowSeparator()
                    currencyRow(
                        code: "$",
                        title: "USD",
                        subtitle: "US Dollar",
                        currency: .usd
                    )
                }
            }

            Text("Only two currencies are supported: IDR (main/default) and USD. Switching re-labels every amount.")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SettingsSheetMetrics.horizontalPadding)
        .padding(.top, 12)
        .padding(.bottom, SettingsSheetMetrics.bottomPadding)
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + SettingsSheetMetrics.detentAdjustment
            : 261.2
    }

    // MARK: - Rows

    private func currencyRow(code: String, title: String, subtitle: String, currency: Currency) -> some View {
        let isSelected = store.data.settings.currency == currency
        return Button {
            select(currency)
        } label: {
            HStack(spacing: MontraSpacing.sm) {
                ZStack {
                    Circle()
                        .fill(MontraColor.fill)
                    Text(code)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: MontraSpacing.sm)

                if isSelected {
                    SettingsCheckmark()
                }
            }
            .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
            .padding(.vertical, 12)
            .frame(minHeight: SettingsSheetMetrics.twoLineRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(subtitle)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Selection

    private func select(_ currency: Currency) {
        let current = store.data.settings.currency
        guard currency != current else {
            dismiss()
            return
        }
        if currency == .usd {
            isShowingUSDConfirmation = true
        } else {
            store.setCurrency(.idr)
            dismiss()
        }
    }
}
