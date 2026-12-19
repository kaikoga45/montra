import SwiftUI
import MontraDomain
import MontraLibrary
import MontraDesignSystem

// MARK: - SettingsAppearanceSheet

/// Appearance picker [46]. Selecting an option applies it immediately and closes the sheet.
struct SettingsAppearanceSheet: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dismiss) private var dismiss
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
    }

    // MARK: - Content

    private var header: some View {
        MontraSheetHeader(title: "Appearance", onLeading: { dismiss() })
            .padding(.top, SettingsSheetMetrics.headerTopPadding)
    }

    private var paddedContent: some View {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(AppearancePreference.allCases.enumerated()), id: \.element) { index, preference in
                    if index > 0 {
                        SettingsRowSeparator()
                    }
                    appearanceRow(preference)
                }
            }
        }
        .padding(.horizontal, SettingsSheetMetrics.horizontalPadding)
        .padding(.top, 12)
        .padding(.bottom, SettingsSheetMetrics.bottomPadding)
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + SettingsSheetMetrics.detentAdjustment
            : 280.5
    }

    // MARK: - Rows

    private func appearanceRow(_ preference: AppearancePreference) -> some View {
        let isSelected = store.data.settings.appearance == preference
        return Button {
            store.setAppearance(preference)
            dismiss()
        } label: {
            HStack(spacing: MontraSpacing.sm) {
                SettingsRowIcon(systemName: iconName(for: preference))

                VStack(alignment: .leading, spacing: 2) {
                    Text(preference.displayName)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle(for: preference))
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
        .accessibilityLabel("\(preference.displayName), \(subtitle(for: preference))")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func iconName(for preference: AppearancePreference) -> String {
        switch preference {
        case .system: return "iphone"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    private func subtitle(for preference: AppearancePreference) -> String {
        switch preference {
        case .system: return "Follows your iPhone appearance"
        case .light: return "Always light"
        case .dark: return "Always dark"
        }
    }
}
