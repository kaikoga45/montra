import Foundation
import MontraDesignSystem
import MontraDomain
import SwiftUI

// MARK: - OverviewProfilesSection

/// "Profiles" heading with a See All link and a grouped surface card listing every profile with
/// its opening balance and current balance. Rows switch to the Profiles tab.
/// Matches the reference at default sizes: Title 22 regular heading, Subhead 15 regular accent
/// link, 67pt rows with 14pt horizontal padding, 36pt avatar, full-bleed 1pt separators and a
/// Subhead 15 regular Label balance. At accessibility Dynamic Type sizes rows grow, text wraps
/// and the balance stacks under the labels.
struct OverviewProfilesSection: View {
    let profiles: [Profile]
    let balances: [UUID: Decimal]
    let currency: Currency
    let onSelect: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: MontraSpacing.md) {
            heading

            MontraCard(padding: 0) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(profiles.enumerated()), id: \.element.id) { index, profile in
                        if index > 0 {
                            Rectangle()
                                .fill(MontraColor.separator)
                                .frame(height: 1)
                        }
                        let balance = balances[profile.id] ?? profile.openingBalance
                        Button(action: onSelect) {
                            OverviewProfileRow(
                                profile: profile,
                                balance: balance,
                                currency: currency
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            "\(profile.name), balance \(CurrencyFormatter.format(balance, currency: currency))"
                        )
                        .accessibilityHint("Opens the Profiles tab")
                    }
                }
            }
        }
    }

    private var heading: some View {
        HStack(alignment: .center, spacing: MontraSpacing.sm) {
            Text("Profiles")
                .font(MontraFont.title)
                .foregroundColor(MontraColor.label)
                .lineLimit(1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.75 : 1)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)

            Button(action: onSelect) {
                Text("See All")
                    .font(MontraFont.subhead)
                    .foregroundColor(MontraColor.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("See all profiles")
        }
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 0 : -8)
    }
}

// MARK: - OverviewProfileRow

/// One profile row inside the Overview profiles card. Matches the reference: 67pt height, 36pt
/// avatar at 14pt leading, labels 12pt after the avatar (Body 17 name, Footnote 13 opening),
/// Subhead 15 regular Label balance, 16pt chevron frame at 14pt trailing.
private struct OverviewProfileRow: View {
    let profile: Profile
    let balance: Decimal
    let currency: Currency

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: isAccessibilitySize ? .top : .center, spacing: 12) {
            ProfileAvatar(initial: profile.initial, tone: profile.colorTone, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name)
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Opening \(CurrencyFormatter.format(profile.openingBalance, currency: currency))")
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .lineLimit(isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(isAccessibilitySize ? 1 : 0.8)
                    .fixedSize(horizontal: false, vertical: true)

                if isAccessibilitySize {
                    Text(formattedBalance)
                        .font(MontraFont.subhead)
                        .foregroundColor(MontraColor.label)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }

            if isAccessibilitySize {
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: MontraSpacing.sm)

                Text(formattedBalance)
                    .font(MontraFont.subhead)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .layoutPriority(1)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(MontraColor.tertiaryLabel)
                .frame(width: 16, height: 16)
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

    private var formattedBalance: String {
        CurrencyFormatter.format(balance, currency: currency)
    }
}

// MARK: - Previews

private struct OverviewProfilesSectionPreview: View {
    private let data = SeedData.demo()

    var body: some View {
        ScrollView {
            OverviewProfilesSection(
                profiles: data.profiles,
                balances: BalanceCalculator.balances(in: data),
                currency: data.settings.currency,
                onSelect: {}
            )
            .padding(MontraSpacing.md)
        }
        .background(MontraColor.background.ignoresSafeArea())
    }
}

#Preview("Profiles Section") {
    OverviewProfilesSectionPreview()
}
