import SwiftUI

struct TodayView: View {
    @State private var previewAction: String?

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12: return "Good morning"
        case 12..<18: return "Good afternoon"
        default: return "Good evening"
        }
    }

    var body: some View {
        PlannerPage {
            VStack(alignment: .leading, spacing: 8) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(PlannerStyle.secondaryText)
                Text(greeting)
                    .font(.system(.largeTitle, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Label("Your daily planning space", systemImage: "leaf")
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.sage)
            }

            PlannerCard {
                Text("Daily intention").font(.headline)
                Text("What matters to you today?")
                    .foregroundStyle(PlannerStyle.secondaryText)
                Button("Write an intention") { previewAction = "Daily intention" }
                    .font(.subheadline.weight(.semibold))
            }

            PlannerCard {
                Text("Priorities").font(.headline)
                Text("Choose up to three things to focus on, if you like.")
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.secondaryText)
            }

            PlannerCard {
                Text("Today’s tasks").font(.headline)
                Text("Your tasks for today will appear here.")
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.secondaryText)
                Button("Add a task", systemImage: "plus") { previewAction = "Task entry" }
                    .buttonStyle(.borderedProminent)
            }

            Button("Plan ready", systemImage: "checkmark.circle") { previewAction = "Plan ready" }
                .buttonStyle(.bordered)

            PlannerCard {
                Text("Daily reflection").font(.headline)
                Text("A little space to look back on your day.")
                    .font(.subheadline)
                    .foregroundStyle(PlannerStyle.secondaryText)
            }
        }
        .navigationTitle("Today")
        .navigationBarTitleDisplayMode(.inline)
        .alert(previewAction ?? "", isPresented: Binding(
            get: { previewAction != nil },
            set: { if !$0 { previewAction = nil } }
        )) {
            Button("OK", role: .cancel) { previewAction = nil }
        } message: {
            Text("This feature will be available in a later implementation phase.")
        }
    }
}
