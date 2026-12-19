import SwiftUI

// MARK: - MontraSegmentedControl

/// Thin wrapper over the native SwiftUI segmented `Picker`: equal-width, full-width and system-tinted.
public struct MontraSegmentedControl<Value: Hashable>: View {
    private let options: [Value]
    private let title: (Value) -> String
    @Binding private var selection: Value

    public init(
        options: [Value],
        title: @escaping (Value) -> String,
        selection: Binding<Value>
    ) {
        self.options = options
        self.title = title
        self._selection = selection
    }

    /// Trailing-closure friendly initializer; equivalent to `init(options:title:selection:)`.
    public init(
        options: [Value],
        selection: Binding<Value>,
        title: @escaping (Value) -> String
    ) {
        self.options = options
        self.title = title
        self._selection = selection
    }

    public var body: some View {
        Picker("", selection: $selection) {
            ForEach(options, id: \.self) { option in
                Text(title(option))
                    .tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .tint(MontraColor.accent)
        .frame(maxWidth: .infinity, minHeight: 36)
    }
}

// MARK: - Previews

private struct MontraSegmentedControlPreview: View {
    @State private var period = 2
    @State private var mode = 0
    private let periods = ["Month", "Year", "All Time"]
    private let modes = ["All", "Income", "Expense"]

    var body: some View {
        MontraPreviewContainer {
            MontraSegmentedControl(options: [0, 1, 2], title: { periods[$0] }, selection: $period)
            MontraCard(padding: 12) {
                MontraSegmentedControl(options: [0, 1, 2], selection: $mode) { modes[$0] }
            }
        }
    }
}

#Preview("Segmented Control") {
    MontraSegmentedControlPreview()
}
