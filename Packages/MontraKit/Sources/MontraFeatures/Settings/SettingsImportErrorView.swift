import SwiftUI
import MontraDesignSystem

// MARK: - SettingsImportErrorView

/// Error state [45]: 72pt red x circle, regular-title failure explanation, expected-columns card
/// and "Try Another File" / "Cancel" actions.
struct SettingsImportErrorView: View {
    let failure: SettingsImportModel.Failure
    let onTryAnotherFile: () -> Void
    let onCancel: () -> Void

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
                    .fill(MontraColor.red)
                Image(systemName: "xmark")
                    .font(.system(size: 24, weight: .regular))
                    .foregroundColor(MontraColor.onAccent)
                    .frame(width: 34, height: 34)
            }
            .frame(width: 72, height: 72)
            .accessibilityHidden(true)

            Text("Import Failed")
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text(failure.message)
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if failure.showsColumns {
                MontraCard(padding: SettingsSheetMetrics.rowHorizontalPadding) {
                    Text("date · description · category · profile · type · amount")
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.label)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            }

            MontraPrimaryButton(title: "Try Another File", action: onTryAnotherFile)

            MontraTextButton(title: "Cancel", action: onCancel)
        }
        .padding(.horizontal, SettingsSheetMetrics.horizontalPadding)
        .padding(.top, 29)
        .padding(.bottom, SettingsSheetMetrics.bottomPadding)
        .frame(maxWidth: .infinity)
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + SettingsSheetMetrics.detentAdjustment
            : SettingsSheetMetrics.importErrorInitialHeight
    }
}
