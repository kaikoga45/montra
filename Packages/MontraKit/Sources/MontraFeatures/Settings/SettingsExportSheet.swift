import SwiftUI
import MontraDomain
import MontraLibrary
import MontraDesignSystem

// MARK: - SettingsExportSheet

/// Export picker [15]: choose one profile or all profiles, then share the generated CSV file.
struct SettingsExportSheet: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var shareItem: SettingsShareItem?
    @State private var exportErrorMessage: String?
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, SettingsSheetMetrics.exportHeaderTopPadding)

            ScrollView {
                paddedContent
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .settingsSheetNaturalHeight {
            VStack(spacing: 0) {
                header
                    .padding(.top, SettingsSheetMetrics.exportHeaderTopPadding)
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
        .sheet(item: $shareItem) { item in
            SettingsActivityView(activityItems: [item.url])
        }
        .alert("Export Failed", isPresented: exportErrorBinding) {
            Button("OK", role: .cancel) { exportErrorMessage = nil }
        } message: {
            Text(exportErrorMessage ?? "")
        }
    }

    // MARK: - Derived search state

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingProfiles: [Profile] {
        guard !trimmedQuery.isEmpty else { return store.data.profiles }
        return store.data.profiles.filter { SettingsFormatting.matches(query: query, in: $0.name) }
    }

    private var showsAllProfiles: Bool {
        trimmedQuery.isEmpty || SettingsFormatting.matches(query: query, in: "All Profiles")
    }

    private var showsEmptyResults: Bool {
        matchingProfiles.isEmpty && !showsAllProfiles
    }

    private var sheetHeight: CGFloat {
        contentHeight > 0
            ? contentHeight + SettingsSheetMetrics.detentAdjustment
            : SettingsSheetMetrics.exportPopulatedInitialHeight(profileCount: store.data.profiles.count)
    }

    // MARK: - Content

    private var paddedContent: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            MontraSearchField(text: $query, placeholder: "Search profiles")

            if showsEmptyResults {
                MontraCompactEmptyStateCard(
                    message: "No profiles match \"\(trimmedQuery)\". Try a different search."
                ) {
                    query = ""
                }
            } else {
                Text("Choose a profile to export only its transactions, or export everything in one file.")
                    .font(MontraFont.subhead)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: MontraSpacing.md) {
                    if !matchingProfiles.isEmpty {
                        profilesCard(matchingProfiles)
                    }

                    if showsAllProfiles {
                        allProfilesCard
                    }
                }
            }
        }
        .padding(.horizontal, SettingsSheetMetrics.horizontalPadding)
        .padding(.top, MontraSpacing.md)
        .padding(.bottom, SettingsSheetMetrics.bottomPadding)
    }

    // MARK: - Header

    private var header: some View {
        ZStack(alignment: .topTrailing) {
            MontraSheetHeader(title: "Export CSV", onLeading: { dismiss() })

            ZStack {
                Circle()
                    .fill(MontraColor.fill)
                    .frame(width: 36, height: 36)
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(MontraColor.label)
            }
            .frame(width: 44, height: 44)
            .padding(.trailing, SettingsSheetMetrics.horizontalPadding)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: - Rows

    private func profilesCard(_ profiles: [Profile]) -> some View {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(profiles.enumerated()), id: \.element.id) { index, profile in
                    if index > 0 {
                        SettingsRowSeparator()
                    }
                    profileRow(profile)
                }
            }
        }
    }

    private func profileRow(_ profile: Profile) -> some View {
        let count = SettingsFormatting.transactionCount(for: profile.id, in: store.data)
        return Button {
            export(profileIDs: [profile.id])
        } label: {
            HStack(spacing: MontraSpacing.sm) {
                ProfileAvatar(initial: profile.initial, tone: profile.colorTone, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.name)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(SettingsFormatting.transactionsLabel(count))
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: MontraSpacing.sm)

                chevron
            }
            .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
            .padding(.vertical, 12)
            .frame(minHeight: SettingsSheetMetrics.twoLineRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(profile.name), \(SettingsFormatting.transactionsLabel(count))")
        .accessibilityAddTraits(.isButton)
    }

    private var allProfilesCard: some View {
        let total = store.data.transactions.count
        return MontraCard(padding: 0) {
            Button {
                export(profileIDs: nil)
            } label: {
                HStack(spacing: MontraSpacing.sm) {
                    SettingsRowIcon(systemName: "square.3.layers.3d")

                    VStack(alignment: .leading, spacing: 2) {
                        Text("All Profiles")
                            .font(MontraFont.body)
                            .foregroundColor(MontraColor.label)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(SettingsFormatting.transactionsLabel(total)) · one combined file")
                            .font(MontraFont.footnote)
                            .foregroundColor(MontraColor.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: MontraSpacing.sm)

                    chevron
                }
                .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
                .padding(.vertical, 12)
                .frame(minHeight: SettingsSheetMetrics.twoLineRowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("All Profiles, \(SettingsFormatting.transactionsLabel(total)), one combined file")
            .accessibilityAddTraits(.isButton)
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 15, weight: .regular))
            .foregroundColor(MontraColor.tertiaryLabel)
            .frame(width: 16, height: 16)
            .accessibilityHidden(true)
    }

    // MARK: - Export

    private var exportErrorBinding: Binding<Bool> {
        Binding(
            get: { exportErrorMessage != nil },
            set: { if !$0 { exportErrorMessage = nil } }
        )
    }

    private func export(profileIDs: Set<UUID>?) {
        let result = store.exportCSV(profileIDs: profileIDs)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(result.fileDisplayName)
        do {
            try result.csv.write(to: url, atomically: true, encoding: .utf8)
            shareItem = SettingsShareItem(url: url)
        } catch {
            exportErrorMessage = "The CSV file couldn't be saved. \(error.localizedDescription)"
        }
    }
}

// MARK: - Share item

private struct SettingsShareItem: Identifiable {
    let id = UUID()
    let url: URL
}
