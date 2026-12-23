import SwiftUI

struct OnboardingView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let onFinish: () -> Void
    @State private var page = 0

    private let pages: [(title: String, symbol: String, description: String)] = [
        ("Welcome to MyPlanner", "leaf", "Make a little space for what matters. Build a planning habit at your own pace."),
        ("How Planning Works", "list.bullet.clipboard", "Add tasks, choose up to three priorities if you like, and adjust your plan as the day changes."),
        ("Make Your First Plan", "sun.max", "Open Today to add a task, write an intention, or tap Plan ready for a quiet day.")
    ]

    var body: some View {
        GeometryReader { geometry in
          ScrollView {
            VStack(alignment: .leading, spacing: 24) {
            HStack {
                Spacer()
                Button("Skip") { onFinish() }
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
            }
            Spacer(minLength: 16)
            Image(systemName: pages[page].symbol)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(PlannerStyle.sage)
                .frame(width: 84, height: 84)
                .background(PlannerStyle.sageSurface, in: RoundedRectangle(cornerRadius: 24))
                .accessibilityHidden(true)
            Text(pages[page].title)
                .font(.system(.largeTitle, design: .serif))
                .accessibilityAddTraits(.isHeader)
            Text(pages[page].description)
                .font(.body)
                .foregroundStyle(PlannerStyle.secondaryText)
            if page == 1 {
                Text("Each day you deliberately plan counts toward your streak. One missed day can use your automatic recovery allowance, which returns after seven consecutive planning days.")
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.secondaryText)
            }
            Spacer(minLength: 16)
            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? PlannerStyle.sage : PlannerStyle.secondaryText.opacity(0.25))
                        .frame(width: index == page ? 24 : 8, height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(page + 1) of \(pages.count)")
            if dynamicTypeSize >= .xxxLarge {
                VStack(alignment: .leading, spacing: 12) {
                    nextButton
                    if page > 0 { backButton }
                }
            } else {
                HStack {
                    if page > 0 { backButton }
                    Spacer()
                    nextButton
                }
            }
            }
            .frame(minHeight: max(0, geometry.size.height - 56))
            .padding(28)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
          }
        }
        .foregroundStyle(PlannerStyle.text)
        .background(PlannerStyle.background.ignoresSafeArea())
        .tint(PlannerStyle.sage)
        .interactiveDismissDisabled()
    }

    private var backButton: some View {
        Button("Back") { page -= 1 }
            .buttonStyle(.bordered)
    }

    private var nextButton: some View {
        Button(page == pages.count - 1 ? "Open Today" : page == 0 ? "Get started" : "Continue") {
            if page == pages.count - 1 { onFinish() } else { page += 1 }
        }
        .buttonStyle(.borderedProminent)
        .foregroundStyle(PlannerStyle.onSage)
    }
}
