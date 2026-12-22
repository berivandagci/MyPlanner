import SwiftUI

struct InsightsView: View {
    var body: some View {
        PlannerPage {
            PlannerCard {
                Label("Planning overview", systemImage: "leaf")
                    .font(.headline)
                    .foregroundStyle(PlannerStyle.sage)
                Text("Your planning rhythm will take shape here over time.")
                    .foregroundStyle(PlannerStyle.secondaryText)
            }
        }
        .navigationTitle("Insights")
    }
}
