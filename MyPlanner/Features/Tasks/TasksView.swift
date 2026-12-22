import SwiftUI

struct TasksView: View {
    var body: some View {
        PlannerPage {
            PlannerCard {
                Label("Inbox", systemImage: "tray").font(.headline)
                Text("Tasks without a planned date will appear here.")
                    .foregroundStyle(PlannerStyle.secondaryText)
            }
            ForEach(["Scheduled", "Earlier", "Completed"], id: \.self) { section in
                Text(section)
                    .font(.headline)
                    .foregroundStyle(PlannerStyle.secondaryText)
            }
        }
        .navigationTitle("Tasks")
    }
}
