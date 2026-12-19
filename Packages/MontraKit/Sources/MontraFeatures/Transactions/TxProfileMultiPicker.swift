import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - TxProfileMultiPicker

/// Searchable multi-select profile picker [54] used by the filter sheet. Grouped white card
/// with 64pt avatar rows (no balances), none ticked means all profiles; Done commits, Cancel
/// reverts.
struct TxProfileMultiPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var store: MontraStore
    @Binding private var selection: Set<UUID>

    @State private var working: Set<UUID>
    @State private var query = ""
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight

    private let topInset: CGFloat = 18

    init(selection: Binding<Set<UUID>>) {
        self._selection = selection
        self._working = State(initialValue: selection.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            MontraSheetHeader(
                title: "Profiles",
                leadingTitle: "Cancel",
                trailingTitle: "Done",
                onLeading: { dismiss() },
                onTrailing: {
                    selection = working
                    dismiss()
                }
            )
            .txSheetHeaderHeight()
            .padding(.top, topInset)

            ScrollView {
                paddedContent
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .txSheetNaturalHeight { paddedContent.id(isEmptyList) }
        .onPreferenceChange(TxSheetHeightKey.self) { height in
            contentHeight = height
        }
        .onPreferenceChange(TxSheetHeaderHeightKey.self) { height in
            headerHeight = height
        }
        .background(TxSheetDetentController(height: sheetHeight).frame(width: 1, height: 1))
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Content

    private var paddedContent: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSearchField(text: $query, placeholder: "Search profiles")

            let profiles = filteredProfiles(profiles: store.data.profiles)
            if profiles.isEmpty {
                emptyState
            } else {
                MontraCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(profiles.enumerated()), id: \.element.id) { index, profile in
                            row(profile)
                            if index < profiles.count - 1 {
                                TxRowSeparator()
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.xs)
    }

    private func row(_ profile: Profile) -> some View {
        let isSelected = working.contains(profile.id)
        return Button {
            toggle(profile.id)
        } label: {
            HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: MontraSpacing.sm) {
                ProfileAvatar(initial: profile.initial, tone: profile.colorTone, size: 36)

                Text(profile.name)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)

                Spacer(minLength: MontraSpacing.sm)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(MontraColor.accent)
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 10 : 0)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(profile.name))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    @ViewBuilder
    private var emptyState: some View {
        let trimmedQuery = TxFormat.trimmed(query)
        if trimmedQuery.isEmpty {
            MontraCompactEmptyStateCard(
                icon: "person.2",
                title: "No Profiles",
                message: "There are no profiles to filter by yet.",
                buttonTitle: "Close"
            ) {
                dismiss()
            }
        } else {
            MontraCompactEmptyStateCard(
                message: "No profiles match \"\(trimmedQuery)\". Try a different search."
            ) {
                query = ""
            }
        }
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + topInset + headerHeight + TxSheetMetrics.detentAdjustment
            : estimatedSheetHeight
    }

    private var estimatedSheetHeight: CGFloat {
        let base = topInset + TxSheetMetrics.headerHeight + TxSheetMetrics.detentAdjustment
        let count = filteredProfiles(profiles: store.data.profiles).count
        guard count > 0 else {
            let compactCard: CGFloat = dynamicTypeSize.isAccessibilitySize ? 286 : 198
            return base + 4 + 36 + 16 + compactCard
        }
        let rows = CGFloat(count) * 64 + CGFloat(max(count - 1, 0))
        return base + 4 + 36 + 16 + rows
    }

    // MARK: - Helpers

    private var isEmptyList: Bool {
        filteredProfiles(profiles: store.data.profiles).isEmpty
    }

    private func filteredProfiles(profiles: [Profile]) -> [Profile] {
        guard !TxFormat.trimmed(query).isEmpty else { return profiles }
        return profiles.filter { TxSearch.matches(query: query, in: $0.name) }
    }

    private func toggle(_ id: UUID) {
        if working.contains(id) {
            working.remove(id)
        } else {
            working.insert(id)
        }
    }
}
