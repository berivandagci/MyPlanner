import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct PlannerArchive: Encodable {
    let formatVersion: Int
    let exportedAt: Date
    let tasks: [TaskItem]
    let plans: [PlanItem]
    let entries: [EntryItem]
    let categories: [CategoryItem]
    let planningRecords: [PlanningItem]
    let recoveryRecords: [RecoveryItem]
    let dayEvaluations: [EvaluationItem]
    let preferences: [PreferenceItem]

    struct TaskItem: Encodable {
        let id: UUID
        let title: String
        let plannedDay: String?
        let dueDay: String?
        let timeMinutes: Int?
        let notes: String
        let categoryID: UUID?
        let isCompleted: Bool
        let completedAt: Date?
    }

    struct PlanItem: Encodable {
        let id: UUID
        let day: String
        let intention: String
        let reflection: String
    }

    struct EntryItem: Encodable {
        let id: UUID
        let taskID: UUID
        let planID: UUID
        let day: String
        let originalTitle: String
        let displayTitle: String?
        let addedAt: Date
        let status: String
        let destinationDay: String?
        let priorityPosition: Int?
    }

    struct CategoryItem: Encodable {
        let id: UUID
        let name: String
        let sortOrder: Int
    }

    struct PlanningItem: Encodable {
        let id: UUID
        let day: String
        let activityAt: Date
        let timeZoneID: String
    }

    struct RecoveryItem: Encodable {
        let id: UUID
        let day: String
        let timeZoneID: String
        let streakID: UUID
    }

    struct EvaluationItem: Encodable {
        let id: UUID
        let day: String
        let outcome: String
        let timeZoneID: String
    }

    struct PreferenceItem: Encodable {
        let appearance: String
        let showsPlanningGuidance: Bool
        let deferredReviewDay: String?
        let lastObservedTimeZoneID: String?
        let onboardingCompleted: Bool
        let remindersEnabled: Bool
        let reminderMinutes: Int
        let categoriesSeeded: Bool
    }
}

@ModelActor
actor PlannerArchiveExporter {
    func export() throws -> Data {
        let context = modelContext
        let tasks = try context.fetch(FetchDescriptor<PlannerTask>()).map {
            PlannerArchive.TaskItem(id: $0.id, title: $0.title, plannedDay: $0.plannedDay,
                                    dueDay: $0.dueDay, timeMinutes: $0.timeMinutes, notes: $0.notes,
                                    categoryID: $0.categoryID, isCompleted: $0.isCompleted, completedAt: $0.completedAt)
        }
        let plans = try context.fetch(FetchDescriptor<DailyPlan>()).map {
            PlannerArchive.PlanItem(id: $0.id, day: $0.day, intention: $0.intention, reflection: $0.reflection)
        }
        let entries = try context.fetch(FetchDescriptor<DailyTaskEntry>()).map {
            PlannerArchive.EntryItem(id: $0.id, taskID: $0.taskID, planID: $0.planID, day: $0.day,
                                     originalTitle: $0.originalTitle, displayTitle: $0.displayTitle,
                                     addedAt: $0.addedAt, status: $0.status, destinationDay: $0.destinationDay,
                                     priorityPosition: $0.priorityPosition)
        }
        let categories = try context.fetch(FetchDescriptor<TaskCategory>()).map {
            PlannerArchive.CategoryItem(id: $0.id, name: $0.name, sortOrder: $0.sortOrder)
        }
        let planning = try context.fetch(FetchDescriptor<PlanningRecord>()).map {
            PlannerArchive.PlanningItem(id: $0.id, day: $0.day, activityAt: $0.activityAt, timeZoneID: $0.timeZoneID)
        }
        let recovery = try context.fetch(FetchDescriptor<RecoveryRecord>()).map {
            PlannerArchive.RecoveryItem(id: $0.id, day: $0.day, timeZoneID: $0.timeZoneID, streakID: $0.streakID)
        }
        let evaluations = try context.fetch(FetchDescriptor<DayEvaluation>()).map {
            PlannerArchive.EvaluationItem(id: $0.id, day: $0.day, outcome: $0.outcome, timeZoneID: $0.timeZoneID)
        }
        let preferences = try context.fetch(FetchDescriptor<AppPreferences>()).map {
            PlannerArchive.PreferenceItem(appearance: $0.appearance, showsPlanningGuidance: $0.showsPlanningGuidance,
                                          deferredReviewDay: $0.deferredReviewDay, lastObservedTimeZoneID: $0.lastObservedTimeZoneID,
                                          onboardingCompleted: $0.onboardingCompleted, remindersEnabled: $0.remindersEnabled,
                                          reminderMinutes: $0.reminderMinutes, categoriesSeeded: $0.categoriesSeeded)
        }
        let archive = PlannerArchive(formatVersion: 1, exportedAt: .now, tasks: tasks, plans: plans,
                                     entries: entries, categories: categories, planningRecords: planning,
                                     recoveryRecords: recovery, dayEvaluations: evaluations, preferences: preferences)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(archive)
    }
}

@MainActor
struct DataManagementService {
    let context: ModelContext

    func deleteAll() throws {
        do {
            try remove(PlannerTask.self)
            try remove(DailyTaskEntry.self)
            try remove(DailyPlan.self)
            try remove(TaskCategory.self)
            try remove(PlanningRecord.self)
            try remove(RecoveryRecord.self)
            try remove(DayEvaluation.self)
            try remove(AppPreferences.self)
            let preferences = AppPreferences()
            preferences.categoriesSeeded = true
            context.insert(preferences)
            for (index, name) in TaskService.suggestedCategoryNames.enumerated() {
                context.insert(TaskCategory(name: name, sortOrder: index))
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        ReminderService(context: context).cancelAll()
    }

    private func remove<T: PersistentModel>(_ type: T.Type) throws {
        for item in try context.fetch(FetchDescriptor<T>()) { context.delete(item) }
    }
}

struct PlannerExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
