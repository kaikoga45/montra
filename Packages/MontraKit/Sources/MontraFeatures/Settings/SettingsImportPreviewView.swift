import SwiftUI
import MontraDomain
import MontraLibrary
import MontraDesignSystem

// MARK: - SettingsImportPreviewView

/// Preview state [43]: one summary card (file + counts), red skipped-row card, target profile row,
/// duplicate handling card, primary confirm action and the nothing-written footnote.
struct SettingsImportPreviewView: View {
    @EnvironmentObject private var store: MontraStore
    @ObservedObject var model: SettingsImportModel
    let plan: CSVImportPlan

    @State private var isShowingTargetPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.sm) {
            summaryCard

            if !plan.issues.isEmpty {
                issuesCard
            }

            if targetProfile != nil {
                targetSection
            }

            if plan.duplicateCount > 0 {
                duplicatesCard
            }

            MontraPrimaryButton(title: importButtonTitle, isEnabled: model.importCount > 0) {
                model.commit(store: store)
            }

            Text("Nothing is written until you confirm. Skipped rows are never imported.")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $isShowingTargetPicker) {
            SettingsProfilePickerSheet(
                profiles: store.data.profiles,
                selectedProfileID: targetProfile?.id,
                onSelect: { profile in
                    model.replan(targetProfileID: profile.id, store: store)
                }
            )
        }
    }

    // MARK: - Derived values

    private var targetProfile: Profile? {
        if let id = model.targetProfileID, let profile = store.data.profiles.first(where: { $0.id == id }) {
            return profile
        }
        return store.data.profiles.first
    }

    private var targetProfileName: String {
        targetProfile?.name ?? "your profile"
    }

    private var skipDuplicatesBinding: Binding<Bool> {
        Binding(
            get: { model.skipDuplicates },
            set: { model.setSkipDuplicates($0, store: store) }
        )
    }

    private var importButtonTitle: String {
        let count = model.importCount
        return "Import \(count) Transaction\(count == 1 ? "" : "s")"
    }

    private var duplicateMessage: String {
        if plan.duplicateCount == 1 {
            return "1 row already exists in \(targetProfileName)."
        }
        return "\(plan.duplicateCount) rows already exist in \(targetProfileName)."
    }

    private var skippedValue: String {
        let count = plan.issues.count
        return "\(count) row\(count == 1 ? "" : "s")"
    }

    // MARK: - Summary

    private var summaryCard: some View {
        MontraCard(padding: 0) {
            VStack(spacing: 0) {
                fileRow
                SettingsRowSeparator()
                MontraValueRow(
                    title: "Rows found",
                    value: "\(plan.rowsFound)",
                    valueColor: MontraColor.label
                )
                SettingsRowSeparator()
                MontraValueRow(
                    title: "Valid",
                    value: "\(plan.validCount)",
                    valueColor: MontraColor.green
                )
                SettingsRowSeparator()
                MontraValueRow(
                    title: "Skipped",
                    value: skippedValue,
                    valueColor: plan.issues.isEmpty ? MontraColor.secondaryLabel : MontraColor.red
                )
            }
        }
    }

    private var fileRow: some View {
        HStack(spacing: MontraSpacing.sm) {
            Image(systemName: "doc.text")
                .font(.system(size: 18, weight: .regular))
                .foregroundColor(MontraColor.accent)
                .frame(width: 20, height: 20)
                .accessibilityHidden(true)

            Text(model.fileName)
                .font(MontraFont.body)
                .foregroundColor(MontraColor.label)
                .lineLimit(2)
                .truncationMode(.middle)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, SettingsSheetMetrics.rowHorizontalPadding)
        .padding(.vertical, 12)
        .frame(minHeight: SettingsSheetMetrics.rowHeight)
    }

    // MARK: - Skipped rows

    private var issuesCard: some View {
        MontraCard(padding: SettingsSheetMetrics.rowHorizontalPadding) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(plan.issues.enumerated()), id: \.element.id) { _, issue in
                    Text("Row \(issue.rowNumber) — \(issue.reason)")
                        .font(MontraFont.footnote)
                        .foregroundColor(MontraColor.red)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("Row \(issue.rowNumber): \(issue.reason)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Target profile

    private var targetSection: some View {
        MontraCard(padding: 0) {
            Button {
                isShowingTargetPicker = true
            } label: {
                MontraValueRow(
                    title: "Import into",
                    value: targetProfileName,
                    showsChevron: true,
                    valueColor: MontraColor.secondaryLabel
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Import into \(targetProfileName)")
        }
    }

    // MARK: - Duplicates

    private var duplicatesCard: some View {
        MontraCard(padding: SettingsSheetMetrics.rowHorizontalPadding) {
            VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                Text(duplicateMessage)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.label)
                    .fixedSize(horizontal: false, vertical: true)

                MontraSegmentedControl(
                    options: [true, false],
                    title: { $0 ? "Skip duplicates" : "Import all rows" },
                    selection: skipDuplicatesBinding
                )
            }
        }
    }
}
