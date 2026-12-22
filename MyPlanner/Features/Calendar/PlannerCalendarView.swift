import SwiftUI

struct PlannerCalendarView: View {
    var body: some View {
        PlannerPage {
            PlannerCard {
                Label("Planning calendar", systemImage: "calendar")
                    .font(.headline)
                Text("Your monthly and weekly plans will appear here.")
                    .foregroundStyle(PlannerStyle.secondaryText)
            }
        }
        .navigationTitle("Calendar")
    }
}
