import SwiftUI
import SwiftData

struct InsightsView: View {
    @Query private var evaluations: [DayEvaluation]
    @State private var showTasks = false
    @Query private var tasks: [PlannerTask]

    private var streak: StreakState { StreakState(evaluations: evaluations) }
    private var monthPrefix: String { String(PlanningDay.key().prefix(7)) }
    private var monthCount: Int {
        evaluations.filter { $0.day.hasPrefix(monthPrefix) && $0.outcome == DayOutcome.active.rawValue }.count
    }

    var body: some View {
        PlannerPage {
            PlannerCard {
                Label("Planning overview", systemImage: "leaf")
                    .font(.headline)
                    .foregroundStyle(PlannerStyle.sage)
                LabeledContent("Current streak", value: "\(streak.current) days")
                LabeledContent("Longest streak", value: "\(streak.best) days")
                LabeledContent("Planned this month", value: "\(monthCount) days")
            }
            PlannerCard {
                Text("Recovery").font(.headline)
                if streak.current == 0 {
                    Text("A new streak starts with one recovery day available.")
                        .foregroundStyle(PlannerStyle.secondaryText)
                } else if streak.recoveryAvailable {
                    Label("Recovery available", systemImage: "moon")
                        .foregroundStyle(PlannerStyle.lavender)
                } else {
                    Text("Recovery used")
                        .foregroundStyle(PlannerStyle.secondaryText)
                    ProgressView(value: Double(streak.replenishmentProgress), total: 7)
                        .tint(PlannerStyle.sage)
                    Text("\(streak.replenishmentProgress) of 7 consecutive planning days")
                        .font(.subheadline)
                        .foregroundStyle(PlannerStyle.secondaryText)
                }
            }
            PlannerCard {
                DisclosureGroup("Task overview", isExpanded: $showTasks) {
                    LabeledContent("Open tasks", value: "\(tasks.filter { !$0.isCompleted }.count)")
                    LabeledContent("Completed tasks", value: "\(tasks.filter(\.isCompleted).count)")
                }
            }
        }
        .navigationTitle("Insights")
    }
}
