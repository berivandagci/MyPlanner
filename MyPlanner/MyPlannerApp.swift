import SwiftUI
import SwiftData

@main
struct MyPlannerApp: App {
    private let container: ModelContainer?

    init() {
        let schema = Schema([
            AppPreferences.self, PlannerTask.self, TaskCategory.self,
            DailyPlan.self, DailyTaskEntry.self, PlanningRecord.self,
            RecoveryRecord.self, DayEvaluation.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .none)
        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // Keep the existing store intact if it cannot be opened.
            container = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                PlannerRootView()
                    .modelContainer(container)
            } else {
                ContentUnavailableView("Storage unavailable", systemImage: "externaldrive.badge.exclamationmark", description: Text("MyPlanner couldn’t open its local storage. Your data has not been removed."))
            }
        }
    }
}
