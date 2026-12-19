import Foundation
import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OverviewWealthCard

/// Total wealth card: scope header with profile filter pill, formatted total, period delta row
/// and the scrubbable wealth chart. Matches the reference: surface card radius 16, padding 16.
/// At accessibility Dynamic Type sizes the scope label and filter pill stack and wrap.
struct OverviewWealthCard: View {
    let summary: ScopeSummary
    let points: [DailyPoint]
    let period: OverviewPeriod
    let currency: Currency
    let calendar: Calendar
    let scopeName: String
    /// Selected profile when the scope is filtered; `nil` means All Profiles.
    let scopeProfile: Profile?
    let onFilterTap: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        MontraCard {
            VStack(alignment: .leading, spacing: 0) {
                header

                Text(formattedTotal)
                    .font(MontraFont.largeTitle)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(isAccessibilitySize ? 0.4 : 0.55)
                    .accessibilityLabel("Total wealth \(formattedTotal)")

                deltaRow
                    .padding(.top, 8)

                OverviewWealthChart(
                    points: points,
                    period: period,
                    currency: currency,
                    calendar: calendar
                )
                .padding(.top, 6)
            }
        }
    }

    // MARK: Header

    @ViewBuilder
    private var header: some View {
        if isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                scopeLabel(allowsWrap: true)
                accessibilityFilterButton
            }
        } else {
            HStack(alignment: .center, spacing: MontraSpacing.sm) {
                scopeLabel(allowsWrap: false)

                Spacer(minLength: 0)

                compactFilterButton
            }
            .padding(.top, -8)
        }
    }

    private func scopeLabel(allowsWrap: Bool) -> some View {
        Text("TOTAL WEALTH · \(scopeName.uppercased())")
            .font(MontraFont.footnote)
            .foregroundColor(MontraColor.secondaryLabel)
            .lineLimit(allowsWrap ? nil : 1)
            .minimumScaleFactor(allowsWrap ? 1 : 0.7)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(scopeProfile == nil ? "Total wealth for all profiles" : "Total wealth for \(scopeName)")
    }

    /// Default 28pt capsule pill with an expanded 44pt hit target.
    private var compactFilterButton: some View {
        Button(action: onFilterTap) {
            filterPillContent(allowsWrap: false)
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(
                    Capsule(style: .continuous)
                        .fill(MontraColor.fill)
                )
                .padding(.leading, 8)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .layoutPriority(1)
        .accessibilityLabel("Profile filter")
        .accessibilityValue(scopeLabel)
        .accessibilityHint("Opens the profile picker")
    }

    /// Accessibility-size pill on its own row: grows with the text and wraps long names.
    private var accessibilityFilterButton: some View {
        Button(action: onFilterTap) {
            filterPillContent(allowsWrap: true)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    Capsule(style: .continuous)
                        .fill(MontraColor.fill)
                )
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Profile filter")
        .accessibilityValue(scopeLabel)
        .accessibilityHint("Opens the profile picker")
    }

    private func filterPillContent(allowsWrap: Bool) -> some View {
        HStack(spacing: 4) {
            scopeIcon

            Text(scopeLabel)
                .font(MontraFont.footnote)
                .foregroundColor(MontraColor.label)
                .lineLimit(allowsWrap ? nil : 1)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: allowsWrap)

            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(MontraColor.secondaryLabel)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var scopeIcon: some View {
        if let scopeProfile {
            ProfileAvatar(initial: scopeProfile.initial, tone: scopeProfile.colorTone, size: 18)
        } else {
            Image(systemName: "person.2")
                .font(.system(size: 12))
                .foregroundColor(MontraColor.label)
                .accessibilityHidden(true)
        }
    }

    // MARK: Delta

    @ViewBuilder
    private var deltaRow: some View {
        let change = summary.periodChange
        HStack(alignment: isAccessibilitySize ? .firstTextBaseline : .center, spacing: 4) {
            if change != 0 {
                Image(systemName: change > 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(deltaColor(for: change))
                    .frame(width: 14, height: 14)
                    .accessibilityHidden(true)
                (Text("\(CurrencyFormatter.signed(change, currency: currency)) ")
                    .foregroundColor(deltaColor(for: change))
                    + Text(summary.periodLabel)
                    .foregroundColor(MontraColor.secondaryLabel))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("No change yet")
                    .foregroundColor(MontraColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(MontraFont.subhead)
        .lineLimit(isAccessibilitySize ? nil : 1)
        .minimumScaleFactor(isAccessibilitySize ? 1 : 0.8)
    }

    // MARK: Helpers

    private var isAccessibilitySize: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var formattedTotal: String {
        CurrencyFormatter.format(summary.totalWealth, currency: currency)
    }

    private var scopeLabel: String {
        scopeProfile == nil ? "All Profiles" : scopeName
    }

    private func deltaColor(for change: Decimal) -> Color {
        if change > 0 { return MontraColor.green }
        if change < 0 { return MontraColor.red }
        return MontraColor.secondaryLabel
    }
}

// MARK: - Previews

private struct OverviewWealthCardPreview: View {
    private let calendar = Calendar.current

    var body: some View {
        let data = SeedData.demo()
        let summary = WealthAnalytics.summary(period: .month, profileID: nil, data: data, now: Date(), calendar: calendar)
        let points = WealthAnalytics.series(period: .month, profileID: nil, data: data, now: Date(), calendar: calendar)
        ScrollView {
            OverviewWealthCard(
                summary: summary,
                points: points,
                period: .month,
                currency: data.settings.currency,
                calendar: calendar,
                scopeName: "All Profiles",
                scopeProfile: nil,
                onFilterTap: {}
            )
            .padding(MontraSpacing.md)
        }
        .background(MontraColor.background.ignoresSafeArea())
    }
}

#Preview("Wealth Card") {
    OverviewWealthCardPreview()
}
