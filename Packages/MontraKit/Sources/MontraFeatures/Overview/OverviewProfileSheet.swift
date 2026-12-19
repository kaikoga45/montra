import Foundation
import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OverviewProfileSheet

/// Searchable scope picker sheet: choose All Profiles or a single profile for the Overview
/// wealth card. Selecting a row updates the scope and dismisses.
/// Matches the reference `38` / `67`: content-hugging sheet, 16pt horizontal margins and gaps,
/// two-line 67pt rows on a 16pt-radius surface card with 1pt full-bleed separators and a trailing
/// blue checkmark, and `MontraCompactEmptyStateCard` for the No Results state.
///
/// The detent height is derived from the measured header/search block and card height so it
/// hugs content at every Dynamic Type size and recomputes when rows or the empty state change.
struct OverviewProfileSheet: View {
    let profiles: [Profile]
    let balances: [UUID: Decimal]
    let consolidatedBalance: Decimal
    let currency: Currency
    @Binding var selectedProfileID: UUID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query = ""
    @State private var measuredHeaderHeight: CGFloat = 0
    @State private var measuredCardHeight: CGFloat = 0

    /// Fallback estimates used only until the first layout measurement arrives.
    private let estimatedHeaderHeight: CGFloat = 112
    private let rowHeight: CGFloat = 67
    private let separatorHeight: CGFloat = 1
    private let noResultsCardHeight: CGFloat = 196
    private let maximumSheetHeight: CGFloat = 680
    /// Calibration between measured natural content height and the UIKit custom detent.
    private let detentAdjustment: CGFloat = -6.5
    /// Scrollable sheets need room to bring the last row above the home indicator.
    private let scrollBottomPadding: CGFloat = 38

    var body: some View {
        let rows = filteredOptions()
        let selection = effectiveSelection
        let headerHeight = measuredHeaderHeight > 0 ? measuredHeaderHeight : estimatedHeaderHeight
        let cardHeight = measuredCardHeight > 0 ? measuredCardHeight : estimatedCardHeight(for: rows)
        let isScrollable = headerHeight + cardHeight > maximumSheetHeight
        let detentHeight = detentHeight(headerHeight: headerHeight, cardHeight: cardHeight)

        sheetStack(rows: rows, selection: selection, isScrollable: isScrollable)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(MontraColor.background.ignoresSafeArea())
            // SwiftUI's detent configures the initial presentation synchronously (avoiding an
            // iOS 16 full-height flash); the UIKit bridge reliably applies later height changes
            // (search results, no-results card, Dynamic Type) to the live presentation controller.
            .presentationDetents([.height(detentHeight)])
            .presentationDragIndicator(.visible)
            .background(
                OverviewSheetDetentController(height: detentHeight)
                    .frame(width: 1, height: 1)
            )
            .onPreferenceChange(OverviewSheetHeaderHeightKey.self) { measuredHeaderHeight = $0 }
            .onPreferenceChange(OverviewSheetCardHeightKey.self) { measuredCardHeight = $0 }
    }

    // MARK: Content

    private func sheetStack(
        rows: [OverviewProfileOption],
        selection: UUID?,
        isScrollable: Bool
    ) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                MontraSheetHeader(title: "Show Profile", leadingTitle: "Cancel") {
                    dismiss()
                }

                MontraSearchField(text: $query, placeholder: "Search profiles")
                    .padding(.horizontal, MontraSpacing.md)
                    .padding(.top, MontraSpacing.md)
                    .padding(.bottom, MontraSpacing.md)
            }
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: OverviewSheetHeaderHeightKey.self,
                        value: proxy.size.height
                    )
                }
            )

            ScrollView {
                Group {
                    if rows.isEmpty {
                        MontraCompactEmptyStateCard(
                            message: "No profiles match \"\(trimmedQuery)\". Try a different search."
                        ) {
                            query = ""
                        }
                    } else {
                        optionsCard(rows: rows, selection: selection)
                    }
                }
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: OverviewSheetCardHeightKey.self,
                            value: proxy.size.height
                        )
                    }
                )
                .padding(.horizontal, MontraSpacing.md)
                .padding(.bottom, isScrollable ? scrollBottomPadding : 0)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    // MARK: Cards

    private func optionsCard(rows: [OverviewProfileOption], selection: UUID?) -> some View {
        MontraCard(padding: 0) {
            LazyVStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, option in
                    if index > 0 {
                        Rectangle()
                            .fill(MontraColor.separator)
                            .frame(height: separatorHeight)
                    }
                    let isSelected = option.profileID == selection
                    Button {
                        select(option)
                    } label: {
                        OverviewProfileOptionRow(option: option, isSelected: isSelected)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(option.name), \(option.subtitle)")
                    .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
                }
            }
        }
    }

    // MARK: Derived state

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Falls back to All Profiles when the stored scope no longer names an existing profile.
    private var effectiveSelection: UUID? {
        guard let selectedProfileID else { return nil }
        return profiles.contains(where: { $0.id == selectedProfileID }) ? selectedProfileID : nil
    }

    private func estimatedCardHeight(for rows: [OverviewProfileOption]) -> CGFloat {
        guard !rows.isEmpty else { return noResultsCardHeight }
        let count = CGFloat(rows.count)
        return count * rowHeight + max(0, count - 1) * separatorHeight
    }

    /// Content-hugging detent: measured header/search block + measured card height, capped so
    /// long profile lists scroll. The native sheet supplies bottom clearance; the small negative
    /// calibration offset lands the final card ~35pt above the physical bottom without extra
    /// inner bottom padding (matches the shared sheet calibration used by Transactions/Settings).
    private func detentHeight(headerHeight: CGFloat, cardHeight: CGFloat) -> CGFloat {
        let contentHeight = headerHeight + cardHeight
        return min(maximumSheetHeight, max(0, contentHeight + detentAdjustment))
    }

    private func filteredOptions() -> [OverviewProfileOption] {
        var options: [OverviewProfileOption] = [
            OverviewProfileOption(
                id: "all",
                profileID: nil,
                name: "All Profiles",
                subtitle: "Combined · \(CurrencyFormatter.format(consolidatedBalance, currency: currency))",
                initial: nil,
                tone: .blue
            )
        ]
        options.append(contentsOf: profiles.map { profile in
            OverviewProfileOption(
                id: profile.id.uuidString,
                profileID: profile.id,
                name: profile.name,
                subtitle: CurrencyFormatter.format(balances[profile.id] ?? profile.openingBalance, currency: currency),
                initial: profile.initial,
                tone: profile.colorTone
            )
        })
        let needle = trimmedQuery
        guard !needle.isEmpty else { return options }
        return options.filter { OverviewFormatting.matches(query: needle, candidate: $0.name) }
    }

    private func select(_ option: OverviewProfileOption) {
        selectedProfileID = option.profileID
        dismiss()
    }
}

// MARK: - OverviewSheetHeaderHeightKey / OverviewSheetCardHeightKey

private struct OverviewSheetHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct OverviewSheetCardHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - OverviewProfileOption

/// One selectable row model in the profile scope sheet.
private struct OverviewProfileOption: Identifiable {
    let id: String
    let profileID: UUID?
    let name: String
    let subtitle: String
    let initial: String?
    let tone: PaletteTone

    var isAllProfiles: Bool { profileID == nil }
}

// MARK: - OverviewProfileOptionRow

/// Two-line row matching the reference: 67pt high, 14pt horizontal padding, 36pt avatar,
/// 8pt gap to the labels (Body 17 name + Footnote 13 secondary detail), trailing 18pt blue
/// checkmark for the selected row. At accessibility Dynamic Type sizes the row grows and both
/// text lines wrap instead of clipping.
private struct OverviewProfileOptionRow: View {
    let option: OverviewProfileOption
    let isSelected: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: isAccessibilitySize ? .top : .center, spacing: 8) {
            avatar

            VStack(alignment: .leading, spacing: 2) {
                Text(option.name)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true)

                Text(option.subtitle)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .lineLimit(isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(isAccessibilitySize ? 1 : 0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: MontraSpacing.sm)

            Group {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(MontraColor.accent)
                } else {
                    Color.clear
                }
            }
            .frame(width: 18, height: 18)
            .padding(.top, isAccessibilitySize ? 3 : 0)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, isAccessibilitySize ? 14 : 0)
        .frame(height: isAccessibilitySize ? nil : 67)
        .contentShape(Rectangle())
    }

    private var isAccessibilitySize: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    @ViewBuilder
    private var avatar: some View {
        if option.isAllProfiles {
            ZStack {
                Circle()
                    .fill(MontraColor.fill)
                Image(systemName: "square.3.layers.3d.top.filled")
                    .font(.system(size: 16))
                    .foregroundColor(MontraColor.label)
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
        } else {
            ProfileAvatar(initial: option.initial ?? "?", tone: option.tone, size: 36)
        }
    }
}

// MARK: - Previews

private struct OverviewProfileSheetPreview: View {
    @State private var selection: UUID?

    var body: some View {
        let data = SeedData.demo()
        OverviewProfileSheet(
            profiles: data.profiles,
            balances: BalanceCalculator.balances(in: data),
            consolidatedBalance: BalanceCalculator.consolidatedBalance(in: data),
            currency: data.settings.currency,
            selectedProfileID: $selection
        )
    }
}

#Preview("Profile Scope Sheet") {
    OverviewProfileSheetPreview()
}
