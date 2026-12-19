import MontraDesignSystem
import MontraLibrary
import SwiftUI

// MARK: - OnboardingView

/// First-run experience: a four-page carousel followed by the first-profile setup form.
public struct OnboardingView: View {
    @State private var page: Int = 0
    @State private var showSetup: Bool = false

    public init() {}

    public var body: some View {
        ZStack {
            MontraColor.background.ignoresSafeArea()

            if showSetup {
                OnboardingSetupView()
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                carousel
                    .transition(.opacity)
            }
        }
        .tint(MontraColor.accent)
        .animation(.easeInOut(duration: 0.28), value: showSetup)
    }

    // MARK: - Carousel

    private var carousel: some View {
        VStack(spacing: MontraSpacing.md) {
            skipBar

            TabView(selection: $page) {
                ForEach(OnboardingPage.allCases) { item in
                    OnboardingPageContent(page: item)
                        .tag(item.rawValue)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            OnboardingPageControl(
                numberOfPages: OnboardingPage.allCases.count,
                currentPage: $page
            )

            MontraPrimaryButton(title: primaryButtonTitle) {
                advance()
            }
        }
        .padding(.horizontal, MontraSpacing.md)
        .padding(.top, MontraSpacing.sm)
        .padding(.bottom, MontraSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MontraColor.background.ignoresSafeArea())
    }

    private var skipBar: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)

            Button {
                showSetup = true
            } label: {
                Text("Skip")
                    .font(MontraFont.body)
                    .foregroundColor(MontraColor.accent)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Skip onboarding")
        }
        .frame(minHeight: 44)
    }

    // MARK: - Actions

    private var primaryButtonTitle: String {
        guard let current = OnboardingPage(rawValue: page) else { return "Continue" }
        return current.isLast ? "Get Started" : "Continue"
    }

    private func advance() {
        guard let current = OnboardingPage(rawValue: page), !current.isLast else {
            showSetup = true
            return
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            page = min(page + 1, OnboardingPage.allCases.count - 1)
        }
    }
}

// MARK: - Previews

#Preview("Onboarding") {
    OnboardingView()
        .environmentObject(MontraStore.previewEmpty())
        .environmentObject(AppRouter())
}
