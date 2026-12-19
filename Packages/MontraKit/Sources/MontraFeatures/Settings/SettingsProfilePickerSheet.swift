import SwiftUI
import MontraDomain
import MontraDesignSystem

// MARK: - SettingsProfilePickerSheet

/// Searchable single-select profile picker used by the import preview to choose the fallback
/// destination profile: grouped card rows with avatar and trailing blue checkmark.
struct SettingsProfilePickerSheet: View {
    let profiles: [Profile]
    let selectedProfileID: UUID?
    let onSelect: (Profile) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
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
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: - Content

    private var header: some View {
        MontraSheetHeader(title: "Import into", onLeading: { dismiss() })
            .padding(.top, SettingsSheetMetrics.headerTopPadding)
    }

    private var paddedContent: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSearchField(text: $query, placeholder: "Search profiles")

            if filteredProfiles.isEmpty {
                MontraCompactEmptyStateCard(
                    message: "No profiles match \"\(trimmedQuery)\". Try a different search."
                ) {
                    query = ""
                }
            } else {
                MontraCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredProfiles.enumerated()), id: \.element.id) { index, profile in
                            if index > 0 {
                                SettingsRowSeparator()
                            }
                            profileRow(profile)
                        }
                    }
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
            : SettingsSheetMetrics.profilePickerInitialHeight(profileCount: profiles.count)
    }

    // MARK: - Helpers

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredProfiles: [Profile] {
        guard !trimmedQuery.isEmpty else { return profiles }
        return profiles.filter { SettingsFormatting.matches(query: query, in: $0.name) }
    }

    private func profileRow(_ profile: Profile) -> some View {
        let isSelected = profile.id == selectedProfileID
        return Button {
            onSelect(profile)
            dismiss()
        } label: {
            HStack(spacing: MontraSpacing.sm) {
                ProfileAvatar(initial: profile.initial, tone: profile.colorTone, size: 36)

                Text(profile.name)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: MontraSpacing.sm)

                if isSelected {
                    SettingsCheckmark()
                }
            }
            .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
            .padding(.vertical, 12)
            .frame(minHeight: SettingsSheetMetrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
