import SwiftUI
import MontraDesignSystem

// MARK: - SettingsImportSuccessView

/// Success state [44]: 72pt green check circle, regular-title confirmation, body message,
/// "View Transactions" primary and "Done" text action.
struct SettingsImportSuccessView: View {
    let outcome: SettingsImportModel.Outcome
    let onViewTransactions: () -> Void
    let onDone: () -> Void

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            paddedContent
        }
        .background(MontraColor.background.ignoresSafeArea())
        .settingsSheetNaturalHeight { paddedContent }
        .onPreferenceChange(SettingsSheetHeightKey.self) { height in
            contentHeight = height
        }
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
        .background(SettingsSheetDetentController(height: sheetHeight).frame(width: 1, height: 1))
    }

    // MARK: - Content

    private var paddedContent: some View {
        VStack(spacing: MontraSpacing.md) {
            ZStack {
                Circle()
                    .fill(MontraColor.green)
                Image(systemName: "checkmark")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundColor(MontraColor.onAccent)
                    .frame(width: 34, height: 34)
            }
            .frame(width: 72, height: 72)
            .accessibilityHidden(true)

            Text("Import Complete")
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text(outcome.message)
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            MontraPrimaryButton(title: "View Transactions", action: onViewTransactions)

            MontraTextButton(title: "Done", action: onDone)
        }
        .padding(.horizontal, SettingsSheetMetrics.horizontalPadding)
        .padding(.top, 29)
        .padding(.bottom, SettingsSheetMetrics.bottomPadding)
        .frame(maxWidth: .infinity)
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + SettingsSheetMetrics.detentAdjustment
            : SettingsSheetMetrics.importSuccessInitialHeight
    }
}
