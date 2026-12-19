import SwiftUI
import MontraDesignSystem

// MARK: - SettingsImportLoadingView

/// Loading state [42]: file chip, linear progress, the three import steps and the keep-open note.
struct SettingsImportLoadingView: View {
    let fileName: String
    let phase: SettingsImportModel.Phase

    var body: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            SettingsImportFileChip(fileName: fileName, rowsText: rowsText)

            progressBar
                .frame(height: 8)

            VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                stepRow(title: "Reading file", state: readingState)
                stepRow(title: parsingTitle, state: parsingState)
                stepRow(title: "Validating rows", state: validatingState)
            }

            Text("Keep Montra open while importing. Cancelling here writes nothing.")
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Derived state

    private enum StepState {
        case completed
        case active
        case pending
    }

    private var rowsFound: Int? {
        switch phase {
        case .reading(let rowsFound):
            return rowsFound
        case .parsing(let rowsFound, _):
            return rowsFound
        case .validating(let rowsFound):
            return rowsFound
        default:
            return nil
        }
    }

    private var rowsText: String {
        guard let rowsFound else { return "Reading…" }
        return SettingsFormatting.rowsFoundLabel(rowsFound)
    }

    private var parseProgress: Double? {
        if case .parsing(_, let progress) = phase {
            return progress
        }
        return nil
    }

    private var isValidating: Bool {
        if case .validating = phase { return true }
        return false
    }

    private var readingState: StepState {
        rowsFound == nil ? .active : .completed
    }

    private var parsingState: StepState {
        guard rowsFound != nil else { return .pending }
        return isValidating ? .completed : .active
    }

    private var validatingState: StepState {
        isValidating ? .active : .pending
    }

    private var parsingTitle: String {
        if isValidating {
            return "Parsing rows — 100%"
        }
        let progress = parseProgress ?? 0
        let percent = Int((progress * 100).rounded())
        return "Parsing rows — \(percent)%"
    }

    // MARK: - Pieces

    @ViewBuilder
    private var progressBar: some View {
        if let parseProgress {
            ProgressView(value: min(max(parseProgress, 0), 1))
                .progressViewStyle(.linear)
                .tint(MontraColor.accent)
        } else if isValidating {
            ProgressView(value: 1)
                .progressViewStyle(.linear)
                .tint(MontraColor.accent)
        } else {
            ProgressView()
                .progressViewStyle(.linear)
                .tint(MontraColor.accent)
        }
    }

    private func stepRow(title: String, state: StepState) -> some View {
        HStack(spacing: MontraSpacing.sm) {
            Group {
                switch state {
                case .completed:
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(MontraColor.green)
                case .active:
                    Image(systemName: "arrow.2.circlepath")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(MontraColor.accent)
                case .pending:
                    Image(systemName: "circle")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundColor(MontraColor.tertiaryLabel)
                }
            }
            .frame(width: 18, height: 18)

            Text(title)
                .font(MontraFont.body)
                .foregroundColor(state == .pending ? MontraColor.secondaryLabel : MontraColor.label)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
