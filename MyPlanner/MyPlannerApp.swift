import SwiftUI
import SwiftData

@main
struct MyPlannerApp: App {
    var body: some Scene {
        WindowGroup {
            PlannerStoreRoot()
                .respectPlannerReducedMotion()
        }
    }
}

@MainActor
private struct PlannerStoreRoot: View {
    @State private var container: ModelContainer?
    @State private var openingFailed = false

    var body: some View {
        Group {
            if let container {
                PlannerRootView()
                    .modelContainer(container)
            } else if openingFailed {
                ContentUnavailableView {
                    Label("Storage unavailable", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("MyPlanner couldn’t open its local storage. Your data has not been removed. Please try again.")
                } actions: {
                    Button("Try again") { openStore() }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView("Opening MyPlanner…")
            }
        }
        .task {
            if container == nil && !openingFailed { openStore() }
        }
    }

    private func openStore() {
        let schema = Schema(versionedSchema: PlannerSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .none)
        do {
            container = try ModelContainer(for: schema, migrationPlan: PlannerMigrationPlan.self, configurations: [configuration])
            openingFailed = false
        } catch {
            // Never replace or delete the existing store on an opening failure.
            openingFailed = true
        }
    }
}

// V1 matches the existing persisted model definitions. Keep these definitions
// stable when introducing a future schema version and migration stage.
enum PlannerSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        [AppPreferences.self, PlannerTask.self, TaskCategory.self, DailyPlan.self,
         DailyTaskEntry.self, PlanningRecord.self, RecoveryRecord.self, DayEvaluation.self]
    }
}

enum PlannerMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [PlannerSchemaV1.self] }
    // A single schema version has no migration stages.
    static var stages: [MigrationStage] { [] }
}
