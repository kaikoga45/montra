import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - EditorProfilePicker

/// Content-hugging single-select profile picker [21/61] with balances, a trailing `+` action
/// for creating a profile inline, and the profile already chosen on the other side of a
/// transfer dimmed and disabled. Tapping a row selects it and dismisses immediately.
struct EditorProfilePicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var store: MontraStore
    let title: String
    @Binding private var selectedID: UUID?
    let disabledID: UUID?

    @State private var query = ""
    @State private var showingNewProfile = false
    @State private var newProfileName = ""
    @State private var errorMessage: String?
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = TxSheetMetrics.headerHeight

    private let topInset: CGFloat = 29

    init(title: String, selectedID: Binding<UUID?>, disabledID: UUID? = nil) {
        self.title = title
        self._selectedID = selectedID
        self.disabledID = disabledID
    }

    var body: some View {
        VStack(spacing: 0) {
            MontraSheetHeader(
                title: title,
                leadingTitle: "Cancel",
                onLeading: { dismiss() }
            )
            .overlay(alignment: .topTrailing) {
                Button {
                    newProfileName = ""
                    errorMessage = nil
                    showingNewProfile = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(MontraColor.label, MontraColor.fill)
                        .font(.system(size: 36))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 12)
                .accessibilityLabel("Add")
            }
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
        .alert("New Profile", isPresented: $showingNewProfile) {
            TextField("Profile name", text: $newProfileName)
            Button("Cancel", role: .cancel) {
                newProfileName = ""
            }
            Button("Save") {
                createProfile()
            }
            .disabled(TxFormat.trimmed(newProfileName).isEmpty)
        } message: {
            Text("Create a profile with a zero opening balance. You can adjust it later in Profiles.")
        }
    }

    // MARK: - Content

    private var paddedContent: some View {
        let profiles = filteredProfiles
        let balances = BalanceCalculator.balances(in: store.data)
        let currency = store.data.settings.currency
        return VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSearchField(text: $query, placeholder: "Search profiles")

            if let errorMessage {
                Text(errorMessage)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if profiles.isEmpty {
                emptyState
            } else {
                MontraCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(profiles.enumerated()), id: \.element.id) { index, profile in
                            row(
                                profile: profile,
                                balance: balances[profile.id] ?? profile.openingBalance,
                                currency: currency
                            )
                            if index < profiles.count - 1 {
                                TxRowSeparator()
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.md)
    }

    private var isEmptyList: Bool {
        filteredProfiles.isEmpty
    }

    private var filteredProfiles: [Profile] {
        let profiles = store.data.profiles
        guard !TxFormat.trimmed(query).isEmpty else { return profiles }
        return profiles.filter { TxSearch.matches(query: query, in: $0.name) }
    }

    private func row(profile: Profile, balance: Decimal, currency: Currency) -> some View {
        let isDisabled = profile.id == disabledID
        let isSelected = selectedID == profile.id
        let balanceText = CurrencyFormatter.format(balance, currency: currency)
        var label = "\(profile.name), \(balanceText)"
        if isDisabled { label += ", already selected on the other side" }

        return Button {
            guard !isDisabled else { return }
            selectedID = profile.id
            dismiss()
        } label: {
            HStack(alignment: dynamicTypeSize.isAccessibilitySize ? .top : .center, spacing: MontraSpacing.sm) {
                ProfileAvatar(initial: profile.initial, tone: profile.colorTone, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.name)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
                    Text(balanceText)
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
                }

                Spacer(minLength: MontraSpacing.sm)

                if isSelected && !isDisabled {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(MontraColor.accent)
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 10 : 0)
            .frame(minHeight: 67)
            .contentShape(Rectangle())
            .opacity(isDisabled ? 0.35 : 1)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }

    @ViewBuilder
    private var emptyState: some View {
        let trimmedQuery = TxFormat.trimmed(query)
        if trimmedQuery.isEmpty {
            MontraCompactEmptyStateCard(
                icon: "person.2",
                title: "No Profiles",
                message: "There are no profiles available.",
                buttonTitle: "Add Profile"
            ) {
                newProfileName = ""
                errorMessage = nil
                showingNewProfile = true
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
        let count = filteredProfiles.count
        guard count > 0 else {
            let compactCard: CGFloat = dynamicTypeSize.isAccessibilitySize ? 286 : 198
            return base + 16 + 36 + 16 + compactCard
        }
        let rows = CGFloat(count) * 67 + CGFloat(max(count - 1, 0))
        return base + 16 + 36 + 16 + rows
    }

    // MARK: - Actions

    private func createProfile() {
        let trimmed = TxFormat.trimmed(newProfileName)
        guard !trimmed.isEmpty else {
            errorMessage = MontraStoreError.emptyName.localizedDescription
            return
        }
        do {
            let profile = try store.addProfile(name: trimmed, openingBalance: 0)
            newProfileName = ""
            errorMessage = nil
            selectedID = profile.id
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
