import SwiftUI
import MontraDomain
import MontraLibrary
import MontraDesignSystem

// MARK: - SettingsImportSheet

/// Container for the import flow states. Loading and preview provide a 44pt sheet header;
/// success and error own their full centered layouts.
struct SettingsImportSheet: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: SettingsImportModel
    let onViewTransactions: () -> Void
    let onTryAnotherFile: () -> Void

    @State private var loadingContentHeight: CGFloat = 0
    @State private var previewContentHeight: CGFloat = 0

    var body: some View {
        Group {
            switch model.phase {
            case .reading, .parsing, .validating:
                loadingScreen
            case .preview:
                previewScreen
            case .success(let outcome):
                SettingsImportSuccessView(
                    outcome: outcome,
                    onViewTransactions: {
                        onViewTransactions()
                        dismiss()
                    },
                    onDone: { dismiss() }
                )
            case .failure(let failure):
                SettingsImportErrorView(
                    failure: failure,
                    onTryAnotherFile: onTryAnotherFile,
                    onCancel: { dismiss() }
                )
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .onAppear { model.start(store: store) }
        .onDisappear { model.cancel() }
    }

    // MARK: - Loading [42]

    private var loadingPaddedContent: some View {
        SettingsImportLoadingView(fileName: model.fileName, phase: model.phase)
            .padding(.horizontal, SettingsSheetMetrics.horizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, SettingsSheetMetrics.bottomPadding)
    }

    private var loadingHeader: some View {
        MontraSheetHeader(title: "Import CSV", onLeading: { dismiss() })
            .padding(.top, SettingsSheetMetrics.headerTopPadding)
    }

    private var loadingScreen: some View {
        VStack(spacing: 0) {
            loadingHeader

            ScrollView {
                loadingPaddedContent
            }
        }
        .background(MontraColor.background.ignoresSafeArea())
        .settingsSheetNaturalHeight {
            VStack(spacing: 0) {
                loadingHeader
                loadingPaddedContent
            }
        }
        .onPreferenceChange(SettingsSheetHeightKey.self) { height in
            loadingContentHeight = height
        }
        .presentationDetents([.height(loadingSheetHeight)])
        .presentationDragIndicator(.visible)
        .background(SettingsSheetDetentController(height: loadingSheetHeight).frame(width: 1, height: 1))
    }

    private var loadingSheetHeight: CGFloat {
        loadingContentHeight > 0
            ? loadingContentHeight + SettingsSheetMetrics.detentAdjustment
            : SettingsSheetMetrics.importLoadingInitialHeight
    }

    // MARK: - Preview [43]

    @ViewBuilder
    private var previewScreen: some View {
        if let plan = model.plan {
            let header = MontraSheetHeader(title: "Import Preview", onLeading: { dismiss() })
                .padding(.top, SettingsSheetMetrics.headerTopPadding)
            let paddedContent = SettingsImportPreviewView(model: model, plan: plan)
                .padding(.horizontal, SettingsSheetMetrics.horizontalPadding)
                .padding(.top, MontraSpacing.xs)
                .padding(.bottom, SettingsSheetMetrics.bottomPadding)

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
                previewContentHeight = height
            }
            .presentationDetents([.height(previewSheetHeight(for: plan))])
            .presentationDragIndicator(.visible)
            .background(SettingsSheetDetentController(height: previewSheetHeight(for: plan)).frame(width: 1, height: 1))
        }
    }

    private func previewSheetHeight(for plan: CSVImportPlan) -> CGFloat {
        if previewContentHeight > 0 {
            return previewContentHeight + SettingsSheetMetrics.detentAdjustment
        }
        return SettingsSheetMetrics.importPreviewInitialHeight(
            issueCount: plan.issues.count,
            hasDuplicates: plan.duplicateCount > 0
        )
    }
}
