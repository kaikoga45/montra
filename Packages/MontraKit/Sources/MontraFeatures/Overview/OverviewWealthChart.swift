import Charts
import Foundation
import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OverviewYearTickCandidate

/// One candidate year label on the All Time axis: the calendar year, the logical point index of
/// its first day in the series, and that point's horizontal position as a 0...1 plot fraction.
struct OverviewYearTickCandidate: Equatable {
    let year: Int
    let index: Int
    let fraction: Double
}

// MARK: - OverviewChartModel

/// Precomputed plotting values for the Overview wealth chart so the chart body never recomputes
/// scales, labels or axis ticks while scrubbing.
///
/// Logical `points` mirror the daily series and drive scrubbing/index math. `plotPoints` are the
/// marks drawn by Charts; they match `points` except for a single-point series (first-run All
/// Time), which is widened into a short flat segment so the line still renders visibly.
struct OverviewChartModel {

    struct Point: Identifiable {
        let index: Int
        let date: Date
        let balance: Decimal
        /// X value of the day inside the series (0-based day index).
        let x: Double
        /// Y value: balance converted to `Double` for Charts.
        let y: Double
        var id: Int { index }
    }

    struct PlotPoint: Identifiable {
        let id: Int
        let x: Double
        let y: Double
    }

    let points: [Point]
    let plotPoints: [PlotPoint]
    let xDomain: ClosedRange<Double>
    let yDomain: ClosedRange<Double>
    let axisValues: [Double]
    private let axisLabels: [String]

    init(points rawPoints: [DailyPoint], period: OverviewPeriod, calendar: Calendar) {
        let mapped: [Point] = rawPoints.enumerated().map { index, point in
            Point(
                index: index,
                date: point.date,
                balance: point.balance,
                x: Double(index),
                y: NSDecimalNumber(decimal: point.balance).doubleValue
            )
        }
        self.points = mapped

        let count = mapped.count
        guard count > 0, let first = mapped.first, let last = mapped.last else {
            self.plotPoints = []
            self.xDomain = 0...1
            self.yDomain = 0...1
            self.axisValues = []
            self.axisLabels = []
            return
        }

        // MARK: Y scale

        let values = mapped.map(\.y)
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 0
        let magnitude = max(abs(minValue), abs(maxValue))
        let padding = max(max((maxValue - minValue) * 0.25, magnitude * 0.02), 1)
        self.yDomain = (minValue - padding)...(maxValue + padding)

        // MARK: X scale and plot marks

        let resolvedPlotPoints: [PlotPoint]
        if count == 1 {
            // A single day (first-run All Time) becomes a flat segment spanning a third of the
            // plot, centered on the logical point at x = 0.
            resolvedPlotPoints = [
                PlotPoint(id: 0, x: -1, y: first.y),
                PlotPoint(id: 1, x: 1, y: first.y)
            ]
        } else {
            resolvedPlotPoints = mapped.map { PlotPoint(id: $0.index, x: $0.x, y: $0.y) }
        }
        self.plotPoints = resolvedPlotPoints

        let minX = resolvedPlotPoints.map(\.x).min() ?? 0
        let maxX = resolvedPlotPoints.map(\.x).max() ?? 0
        let inset = period.chartEdgeInset(pointCount: count)
        self.xDomain = (minX - 0.5 - inset)...(maxX + 0.5 + inset)

        // MARK: Axis ticks

        switch period {
        case .month:
            let ticks = Self.evenlySpacedTicks(count: count, maximum: 6)
            self.axisValues = ticks.map { mapped[$0].x }
            self.axisLabels = ticks.map { OverviewFormatting.monthDay(mapped[$0].date) }

        case .year:
            // One tick per month, anchored on the first day of each month (Jan..Dec).
            var indices: [Int] = []
            for point in mapped {
                let isMonthStart = calendar.component(.day, from: point.date) == 1
                if point.index == 0 || isMonthStart {
                    if indices.last != point.index {
                        indices.append(point.index)
                    }
                }
            }
            if indices.count > 12 {
                indices = Self.thin(indices, maximum: 12)
            }
            self.axisValues = indices.map { mapped[$0].x }
            self.axisLabels = indices.map { OverviewFormatting.month(mapped[$0].date) }

        case .allTime:
            // One tick per calendar year across the available span, placed on the first day of
            // each year (the series start for the earliest partial year). A single-year span
            // renders one label centered beneath the chart.
            let span = xDomain.upperBound - xDomain.lowerBound
            var yearStarts: [OverviewYearTickCandidate] = []
            var seenYears = Set<Int>()
            for point in mapped {
                let year = calendar.component(.year, from: point.date)
                if seenYears.insert(year).inserted {
                    let fraction = span > 0 ? (point.x - xDomain.lowerBound) / span : 0
                    yearStarts.append(
                        OverviewYearTickCandidate(year: year, index: point.index, fraction: fraction)
                    )
                }
            }

            if yearStarts.count <= 1 {
                let year = yearStarts.first?.year ?? calendar.component(.year, from: last.date)
                let centerX = (first.x + last.x) / 2
                self.axisValues = [centerX]
                self.axisLabels = [String(format: "%04d", year)]
            } else {
                let chosen = Self.selectedYearTicks(
                    from: yearStarts,
                    maximum: Self.allTimeMaximumYearTicks,
                    minimumSeparation: Self.allTimeMinimumLabelSeparation
                )
                if chosen.count == 1, let only = chosen.first {
                    // Only one year survived collision removal (e.g. a late-December start whose
                    // next Jan 1 tick is just days away): center it like a single-year span.
                    let centerX = (first.x + last.x) / 2
                    self.axisValues = [centerX]
                    self.axisLabels = [String(format: "%04d", only.year)]
                } else {
                    self.axisValues = chosen.map { mapped[$0.index].x }
                    self.axisLabels = chosen.map { String(format: "%04d", $0.year) }
                }
            }
        }
    }

    // MARK: All Time year ticks

    /// Maximum number of year labels drawn on the All Time axis.
    static let allTimeMaximumYearTicks = 6

    /// Minimum horizontal separation between consecutive All Time year labels, as a fraction of
    /// the plot width. A four-digit Footnote 13 label is roughly 32pt wide, so 14% of the plot
    /// leaves a clear gap on iPhone widths while still allowing several ticks.
    static let allTimeMinimumLabelSeparation: Double = 0.14

    /// Chooses All Time year ticks without letting labels collide.
    ///
    /// Candidates are the first day of each calendar year present in the series, with their
    /// horizontal position as a fraction of the plot width. Walking from the newest year
    /// backwards means the latest year anchors the right side and an earlier tick is dropped
    /// whenever it would sit closer than `minimumSeparation` to the next kept tick — typically
    /// the earliest partial year when a series starts in late December and the following Jan 1
    /// tick is only days away. The surviving list is then thinned evenly to at most `maximum`
    /// labels, keeping the first and last.
    static func selectedYearTicks(
        from yearStarts: [OverviewYearTickCandidate],
        maximum: Int,
        minimumSeparation: Double
    ) -> [OverviewYearTickCandidate] {
        guard !yearStarts.isEmpty else { return [] }
        var keptReversed: [OverviewYearTickCandidate] = []
        for candidate in yearStarts.reversed() {
            if let nearestLater = keptReversed.last,
               nearestLater.fraction - candidate.fraction < minimumSeparation {
                continue
            }
            keptReversed.append(candidate)
        }
        let kept = Array(keptReversed.reversed())
        guard kept.count > maximum else { return kept }
        return thin(kept, maximum: maximum)
    }

    // MARK: Axis helpers

    /// X label for one of `axisValues`, or `nil` when the value is not a known tick.
    func axisLabel(for value: Double) -> String? {
        guard let tickIndex = axisValues.firstIndex(where: { abs($0 - value) < 0.001 }) else {
            return nil
        }
        return axisLabels[tickIndex]
    }

    /// Evenly spaced, deduplicated indices across `0..<count` (always including both ends).
    private static func evenlySpacedTicks(count: Int, maximum: Int) -> [Int] {
        guard count > 0 else { return [] }
        let tickCount = min(maximum, count)
        guard tickCount > 1 else { return [0] }
        var result: [Int] = []
        for tick in 0..<tickCount {
            let raw = Double(tick) * Double(count - 1) / Double(tickCount - 1)
            let idx = min(max(Int(raw.rounded()), 0), count - 1)
            if result.last != idx {
                result.append(idx)
            }
        }
        return result
    }

    /// Thins an ordered list to at most `maximum` entries, keeping the first and last.
    private static func thin<T>(_ items: [T], maximum: Int) -> [T] {
        guard items.count > maximum, maximum > 1 else { return items }
        var result: [T] = []
        for tick in 0..<maximum {
            let raw = Double(tick) * Double(items.count - 1) / Double(maximum - 1)
            let idx = min(max(Int(raw.rounded()), 0), items.count - 1)
            result.append(items[idx])
        }
        return result
    }

    // MARK: Scrubbing

    /// Horizontal position of a logical point as a 0...1 fraction of the plot width.
    func xFraction(forIndex index: Int) -> CGFloat {
        let span = xDomain.upperBound - xDomain.lowerBound
        guard span > 0, points.indices.contains(index) else { return 0.5 }
        return CGFloat((points[index].x - xDomain.lowerBound) / span)
    }

    /// Nearest logical point index for a horizontal drag fraction of the plot width.
    func nearestIndex(forFraction fraction: CGFloat) -> Int {
        guard !points.isEmpty else { return 0 }
        let span = xDomain.upperBound - xDomain.lowerBound
        let target = xDomain.lowerBound + Double(fraction) * span
        let raw = Int(target.rounded())
        return min(max(raw, 0), points.count - 1)
    }

    /// Vertical position inside `plot` for a y value, given the fixed y domain.
    func yPosition(for value: Double, in plot: CGRect) -> CGFloat {
        let span = yDomain.upperBound - yDomain.lowerBound
        guard span > 0 else { return plot.midY }
        let fraction = (value - yDomain.lowerBound) / span
        return plot.maxY - CGFloat(fraction) * plot.height
    }
}

// MARK: - OverviewWealthChart

/// Green area and line wealth chart with press-and-drag scrubbing, a vertical rule, a highlighted
/// point and a dark tooltip card clamped inside the chart bounds.
struct OverviewWealthChart: View {
    let points: [DailyPoint]
    let period: OverviewPeriod
    let currency: Currency
    var calendar: Calendar = .current

    @State private var selectedIndex: Int?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Matches the reference tooltip frame (154×71, 10pt padding) and the 76pt chart plot plus
    /// its 13pt axis label row. Larger text settings grow the chart and tooltip bounds; at
    /// accessibility sizes the chart's own text is capped at xxxLarge so axis labels never collide.
    private var tooltipWidth: CGFloat {
        isAccessibilitySize ? 196 : (isEnlargedText ? 172 : 154)
    }

    private var tooltipHeight: CGFloat {
        isAccessibilitySize ? 92 : (isEnlargedText ? 82 : 73)
    }

    private var chartHeight: CGFloat {
        isAccessibilitySize ? 132 : (isEnlargedText ? 110 : 100)
    }

    private var isAccessibilitySize: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var isEnlargedText: Bool {
        dynamicTypeSize > .large
    }

    var body: some View {
        let model = OverviewChartModel(points: points, period: period, calendar: calendar)
        Group {
            if model.points.isEmpty {
                Color.clear
            } else {
                chart(model: model)
            }
        }
        .frame(height: chartHeight)
        .dynamicTypeSize(isAccessibilitySize ? DynamicTypeSize.xxxLarge : dynamicTypeSize)
        .onChange(of: points) { newValue in
            if let selectedIndex, selectedIndex >= newValue.count {
                self.selectedIndex = nil
            }
        }
        .onChange(of: period) { _ in
            selectedIndex = nil
        }
    }

    // MARK: Chart

    private func chart(model: OverviewChartModel) -> some View {
        Chart {
            ForEach(model.plotPoints) { point in
                AreaMark(
                    x: .value("Day", point.x),
                    yStart: .value("Baseline", model.yDomain.lowerBound),
                    yEnd: .value("Balance", point.y)
                )
                .interpolationMethod(.linear)
                // Reference `Chart fill`: Green at 12% opacity.
                .foregroundStyle(MontraColor.green.opacity(0.12))
            }

            ForEach(model.plotPoints) { point in
                LineMark(
                    x: .value("Day", point.x),
                    y: .value("Balance", point.y)
                )
                .interpolationMethod(.linear)
                .foregroundStyle(MontraColor.green)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
        .chartXScale(domain: model.xDomain)
        .chartYScale(domain: model.yDomain)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: model.axisValues) { value in
                // Anchor the label's top-center to its tick value so every label sits centered
                // directly beneath its point (no `centered: true`, which centers labels in the
                // band between ticks, and no default leading anchor, which shifts them right).
                AxisValueLabel(anchor: .top, collisionResolution: .disabled) {
                    if let raw = value.as(Double.self), let label = model.axisLabel(for: raw) {
                        Text(label)
                            .font(period == .allTime ? MontraFont.footnote : MontraFont.caption)
                            .foregroundColor(MontraColor.secondaryLabel)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
        }
        .chartPlotStyle { plotArea in
            plotArea.background(Color.clear)
        }
        .chartOverlay { proxy in
            scrubOverlay(proxy: proxy, model: model)
        }
        .accessibilityLabel("Wealth chart for \(period.title.lowercased())")
    }

    // MARK: Scrubbing

    private func scrubOverlay(proxy: ChartProxy, model: OverviewChartModel) -> some View {
        GeometryReader { geometry in
            let plot = geometry[proxy.plotAreaFrame]
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())

                if let index = selectedIndex, model.points.indices.contains(index),
                   plot.width > 0, plot.height > 0 {
                    let point = model.points[index]
                    let x = plot.minX + model.xFraction(forIndex: index) * plot.width
                    let y = model.yPosition(for: point.y, in: plot)

                    Path { path in
                        path.move(to: CGPoint(x: x, y: plot.minY))
                        path.addLine(to: CGPoint(x: x, y: plot.maxY))
                    }
                    .stroke(
                        MontraColor.accent,
                        style: StrokeStyle(lineWidth: 2, lineCap: .round)
                    )

                    // Reference `Touch dot`: 16pt Accent circle with a 1pt Surface ring.
                    Circle()
                        .fill(MontraColor.accent)
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle()
                                .strokeBorder(MontraColor.surface, lineWidth: 1)
                        )
                        .position(x: x, y: y)

                    tooltip(for: index, model: model)
                        .frame(width: tooltipWidth)
                        .position(
                            x: clampedTooltipX(dotX: x, width: geometry.size.width),
                            y: clampedTooltipY(dotY: y, height: geometry.size.height)
                        )
                }
            }
            .allowsHitTesting(true)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !model.points.isEmpty, plot.width > 0 else { return }
                        let fraction = (value.location.x - plot.minX) / plot.width
                        let index = model.nearestIndex(forFraction: fraction)
                        if selectedIndex != index {
                            selectedIndex = index
                        }
                    }
                    .onEnded { _ in
                        selectedIndex = nil
                    }
            )
            .accessibilityHidden(true)
        }
    }

    // MARK: Tooltip

    private func tooltip(for index: Int, model: OverviewChartModel) -> some View {
        let point = model.points[index]
        let previous = index > 0 ? model.points[index - 1] : nil
        let change: Decimal? = previous.map { point.balance - $0.balance }

        return VStack(alignment: .leading, spacing: 2) {
            Text(tooltipTitle(for: point.date))
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.background)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(CurrencyFormatter.format(point.balance, currency: currency))
                .font(MontraFont.subhead)
                .foregroundColor(MontraColor.background)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            tooltipChangeLine(change: change, previousDate: previous?.date, isFirstPoint: previous == nil)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(width: tooltipWidth, alignment: .leading)
        .background(
            // Reference `Tooltip`: Label fill (black in light, white in dark) with Background
            // and TertiaryLabel text tokens, 10pt Control corner radius, no shadow.
            RoundedRectangle(cornerRadius: MontraRadius.control, style: .continuous)
                .fill(MontraColor.label)
        )
        .allowsHitTesting(false)
    }

    /// Month/Year tooltips show the full weekday date (`Mon, Dec 14`); All Time tooltips label
    /// the touched point by year (`2022`), matching the year-based axis.
    private func tooltipTitle(for date: Date) -> String {
        switch period {
        case .month, .year:
            return OverviewFormatting.tooltipDate(date)
        case .allTime:
            return OverviewFormatting.year(date)
        }
    }

    /// Third tooltip line: Caption 11 weight 400 in `TertiaryLabel` (reference `40` / `41`).
    /// Copy follows the reference: `Opening balance` at the All Time opening point, otherwise the
    /// signed change against the previous point's date (`+Rp1.590.000 vs Dec 11`). Month/Year
    /// have no previous point at their first index, so the line is omitted there.
    @ViewBuilder
    private func tooltipChangeLine(change: Decimal?, previousDate: Date?, isFirstPoint: Bool) -> some View {
        if isFirstPoint {
            if period == .allTime {
                Text("Opening balance")
                    .font(MontraFont.caption)
                    .foregroundColor(MontraColor.tertiaryLabel)
            }
        } else if let change, let previousDate {
            Text("\(CurrencyFormatter.signed(change, currency: currency)) vs \(OverviewFormatting.monthDay(previousDate))")
                .font(MontraFont.caption)
                .foregroundColor(MontraColor.tertiaryLabel)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    // MARK: Tooltip clamping

    private func clampedTooltipX(dotX: CGFloat, width: CGFloat) -> CGFloat {
        let half = tooltipWidth / 2
        let lower = half + 2
        let upper = max(lower, width - half - 2)
        return min(max(dotX, lower), upper)
    }

    private func clampedTooltipY(dotY: CGFloat, height: CGFloat) -> CGFloat {
        let half = tooltipHeight / 2
        let lower = half + 2
        let upper = max(lower, height - half - 2)
        var center = dotY - 8 - half
        if center < lower {
            center = dotY + 8 + half
        }
        return min(max(center, lower), upper)
    }
}

// MARK: - Previews

private struct OverviewWealthChartPreview: View {
    private let points: [DailyPoint] = {
        var result: [DailyPoint] = []
        var balance = Decimal(25_000_000)
        for day in 0..<31 {
            if day == 4 { balance += 6_800_000 }
            if day == 9 { balance -= 1_450_000 }
            if day == 13 { balance -= 420_000 }
            if day == 16 { balance -= 180_000 }
            let date = Calendar.current.date(byAdding: .day, value: day, to: Calendar.current.startOfDay(for: Date())) ?? Date()
            result.append(DailyPoint(date: date, balance: balance))
        }
        return result
    }()

    var body: some View {
        MontraCard {
            OverviewWealthChart(points: points, period: .month, currency: .idr)
        }
        .padding(MontraSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(MontraColor.background.ignoresSafeArea())
    }
}

#Preview("Wealth Chart") {
    OverviewWealthChartPreview()
}

// MARK: - All Time year-tick previews

/// Deterministic daily series for the All Time axis previews.
private enum OverviewChartPreviewData {
    static let calendar = Calendar.current

    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date()
    }

    /// Daily balances from the given start day through the given end day inclusive, with a gentle
    /// deterministic upward drift so the chart has a visible shape.
    static func series(
        year: Int,
        month: Int,
        day: Int,
        throughEndYear endYear: Int,
        endMonth: Int = 12,
        endDay: Int = 31
    ) -> [DailyPoint] {
        let start = date(year, month, day)
        let end = date(endYear, endMonth, endDay)
        var points: [DailyPoint] = []
        var balance = Decimal(25_000_000)
        var cursor = start
        var step = 0
        while cursor <= end && step < 5000 {
            if step > 0 && step % 90 == 0 {
                balance += 1_500_000
            }
            points.append(DailyPoint(date: cursor, balance: balance))
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor), next > cursor else { break }
            cursor = next
            step += 1
        }
        return points
    }

    static func singlePoint() -> [DailyPoint] {
        [DailyPoint(date: date(2026, 12, 17), balance: 25_000_000)]
    }
}

/// Renders the All Time chart for the edge cases that drive year-tick selection: late-December
/// starts, early-January starts, multi-year spans, 6+ year thinning, single-year centering and
/// the single-point first run.
private struct OverviewAllTimeTickPreview: View {
    private let cases: [(title: String, points: [DailyPoint])] = [
        (
            "Late December start — Dec 30, 2025 → Dec 31, 2026 (2025 dropped, 2026 centered)",
            OverviewChartPreviewData.series(year: 2025, month: 12, day: 30, throughEndYear: 2026)
        ),
        (
            "Late December start, multi-year — Dec 30, 2022 → Dec 31, 2026 (2023 … 2026)",
            OverviewChartPreviewData.series(year: 2022, month: 12, day: 30, throughEndYear: 2026)
        ),
        (
            "Early January start — Jan 2, 2024 → Dec 31, 2026 (2024 … 2026)",
            OverviewChartPreviewData.series(year: 2024, month: 1, day: 2, throughEndYear: 2026)
        ),
        (
            "Multi-year span — Mar 15, 2022 → Dec 17, 2026 (2022 … 2026)",
            OverviewChartPreviewData.series(year: 2022, month: 3, day: 15, throughEndYear: 2026, endMonth: 12, endDay: 17)
        ),
        (
            "6+ years thinned — Jun 1, 2017 → Dec 17, 2026 (evenly spaced, max 6)",
            OverviewChartPreviewData.series(year: 2017, month: 6, day: 1, throughEndYear: 2026, endMonth: 12, endDay: 17)
        ),
        (
            "Single year — Jan 1, 2026 → Dec 17, 2026 (one centered label)",
            OverviewChartPreviewData.series(year: 2026, month: 1, day: 1, throughEndYear: 2026, endMonth: 12, endDay: 17)
        ),
        (
            "Single point first run — Dec 17, 2026 (flat line, centered label)",
            OverviewChartPreviewData.singlePoint()
        ),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MontraSpacing.md) {
                ForEach(Array(cases.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                        Text(item.title)
                            .font(MontraFont.footnote)
                            .foregroundColor(MontraColor.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                        MontraCard {
                            OverviewWealthChart(
                                points: item.points,
                                period: .allTime,
                                currency: .idr,
                                calendar: OverviewChartPreviewData.calendar
                            )
                        }
                    }
                }
            }
            .padding(MontraSpacing.md)
        }
        .background(MontraColor.background.ignoresSafeArea())
    }
}

#Preview("All Time — Year Ticks") {
    OverviewAllTimeTickPreview()
}
