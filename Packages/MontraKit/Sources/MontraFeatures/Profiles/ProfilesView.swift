import MontraDesignSystem
import MontraDomain
import MontraLibrary
import SwiftUI

// MARK: - ProfilesView

/// Profiles tab root: searchable consolidated wealth card, profile cards, and a primary
/// `+ New Profile` action. The root `NavigationStack` supplies the navigation chrome.
public struct ProfilesView: View {
    @EnvironmentObject private var store: MontraStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query = ""
    @State private var isCreatingProfile = false

    public init() {}

    /// Design 72 hangs the no-results block 63.5pt below the consolidated card; at accessibility
    /// sizes the block is already taller, so use the standard 16pt block gap to keep it reachable sooner.
    private var emptyStateTopPadding: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? MontraSpacing.md : 63.5
    }

    public var body: some View {
        let data = store.data
        let currency = data.settings.currency
        let summaries = ProfileSummaryBuilder.summaries(from: data)
        let consolidatedBalance = BalanceCalculator.consolidatedBalance(in: data)
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filteredSummaries = ProfileSummaryBuilder.filter(summaries, query: trimmedQuery)

        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: MontraSpacing.md) {
                    MontraSearchField(text: $query, placeholder: "Search profiles")

                    ProfileConsolidatedCard(
                        balance: consolidatedBalance,
                        profileCount: data.profiles.count,
                        currency: currency
                    )

                    if filteredSummaries.isEmpty {
                        if trimmedQuery.isEmpty {
                            MontraEmptyState(
                                icon: "person.2",
                                title: "No Profiles Yet",
                                message: "Add your first profile to start tracking your wealth."
                            )
                            .padding(.top, emptyStateTopPadding)
                        } else {
                            MontraEmptyState(
                                icon: "magnifyingglass",
                                title: "No Results",
                                message: "No profiles match \"\(trimmedQuery)\". Try a different search.",
                                buttonTitle: "Clear Search"
                            ) {
                                query = ""
                            }
                            // Design 72: consolidated card ends 216, 360pt empty-state frame starts at 232
                            // with its icon 63.5pt inside; the 16pt stack gap leaves 63.5pt extra here.
                            .padding(.top, emptyStateTopPadding)
                        }
                    } else {
                        ForEach(filteredSummaries) { summary in
                            NavigationLink(value: ProfileRoute.edit(summary.id)) {
                                ProfileCard(summary: summary, currency: currency)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, MontraSpacing.md)
                .padding(.top, MontraSpacing.sm)
                .padding(.bottom, MontraSpacing.sm)
            }
            .scrollDismissesKeyboard(.interactively)

            MontraPrimaryButton(title: "+ New Profile") {
                isCreatingProfile = true
            }
            .accessibilityLabel(Text("New Profile"))
            .padding(.horizontal, MontraSpacing.md)
            .padding(.top, MontraSpacing.sm)
            // Design 04: Content is 739pt tall with the CTA bottom at 711 -> 28pt below the button.
            // Design 72: CTA bottom sits at 658 of the 739pt content -> 81pt below the button.
            .padding(.bottom, filteredSummaries.isEmpty ? 81 : 28)
        }
        .background(MontraColor.background.ignoresSafeArea())
        .navigationTitle("Profiles")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    isCreatingProfile = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 26))
                        .foregroundColor(MontraColor.accent)
                }
                .accessibilityLabel(Text("New Profile"))
            }
        }
        .navigationDestination(isPresented: $isCreatingProfile) {
            ProfileCreateView()
        }
        .navigationDestination(for: ProfileRoute.self) { route in
            switch route {
            case .edit(let profileID):
                ProfileEditView(profileID: profileID)
            case .new:
                ProfileCreateView()
            }
        }
    }
}

// MARK: - ProfileConsolidatedCard

/// Consolidated wealth summary across every profile.
private struct ProfileConsolidatedCard: View {
    let balance: Decimal
    let profileCount: Int
    let currency: Currency

    var body: some View {
        MontraCard {
            VStack(alignment: .leading, spacing: MontraSpacing.xs) {
                Text("Consolidated Wealth")
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .textCase(.uppercase)
                    .accessibilityLabel(Text("Consolidated Wealth"))

                Text(CurrencyFormatter.format(balance, currency: currency))
                    .font(MontraFont.title)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                Text("Across \(profileCount) \(profileCount == 1 ? "profile" : "profiles") · \(currency.rawValue)")
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - ProfileCard

/// Tappable profile card: avatar, name, chevron, current balance and opening/count summary.
private struct ProfileCard: View {
    let summary: ProfileSummary
    let currency: Currency

    var body: some View {
        MontraCard {
            VStack(alignment: .leading, spacing: MontraSpacing.sm) {
                HStack(spacing: MontraSpacing.sm) {
                    ProfileAvatar(
                        initial: summary.profile.initial,
                        tone: summary.profile.colorTone,
                        size: 36
                    )

                    Text(summary.profile.name)
                        .font(MontraFont.body)
                        .foregroundColor(MontraColor.label)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: MontraSpacing.sm)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(MontraColor.tertiaryLabel)
                        .accessibilityHidden(true)
                }

                Text(CurrencyFormatter.format(summary.balance, currency: currency))
                    .font(MontraFont.title)
                    .foregroundColor(MontraColor.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                Text(subtitle)
                    .font(MontraFont.footnote)
                    .foregroundColor(MontraColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: MontraRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let opening = CurrencyFormatter.format(summary.profile.openingBalance, currency: currency)
        let count = summary.transactionCount
        let noun = count == 1 ? "transaction" : "transactions"
        return "Opening \(opening) · \(count) \(noun)"
    }
}

// MARK: - Previews

#Preview("Profiles") {
    NavigationStack {
        ProfilesView()
    }
    .environmentObject(MontraStore.preview())
    .environmentObject(AppRouter())
    .tint(MontraColor.accent)
}
