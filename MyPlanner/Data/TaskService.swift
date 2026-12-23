import Foundation
import SwiftData

struct TaskDraft {
    var title = ""
    var plannedDay: String?
    var dueDay: String?
    var timeMinutes: Int?
    var notes = ""
    var categoryID: UUID?
    var isPriority = false

    init(plannedDay: String? = nil) {
        self.plannedDay = plannedDay
    }

    init(task: PlannerTask, priority: Bool) {
        title = task.title
        plannedDay = task.plannedDay
        dueDay = task.dueDay
        timeMinutes = task.timeMinutes
        notes = task.notes
        categoryID = task.categoryID
        isPriority = priority
    }
}

enum TaskServiceError: LocalizedError {
    case missingRecord, emptyTitle, priorityLimit, invalidCategory

    var errorDescription: String? {
        switch self {
        case .missingRecord: return "This item is no longer available."
        case .emptyTitle: return "Please enter a title."
        case .priorityLimit: return "A day can have up to three priorities."
        case .invalidCategory: return "This category is no longer available."
        }
    }
}

@MainActor
struct TaskService {
    let context: ModelContext
    static let suggestedCategoryNames = ["Personal", "Work", "Study", "Health", "Other"]

    private func saveChanges(_ changes: () throws -> Void) throws {
        do {
            try changes()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func task(id: UUID) throws -> PlannerTask {
        let target = id
        var descriptor = FetchDescriptor<PlannerTask>(predicate: #Predicate { $0.id == target })
        descriptor.fetchLimit = 1
        guard let task = try context.fetch(descriptor).first else { throw TaskServiceError.missingRecord }
        return task
    }

    func entries(for taskID: UUID) throws -> [DailyTaskEntry] {
        let target = taskID
        return try context.fetch(FetchDescriptor(predicate: #Predicate<DailyTaskEntry> { $0.taskID == target }))
    }

    private func plan(for day: String) throws -> DailyPlan {
        let target = day
        var descriptor = FetchDescriptor<DailyPlan>(predicate: #Predicate { $0.day == target })
        descriptor.fetchLimit = 1
        if let plan = try context.fetch(descriptor).first { return plan }
        let plan = DailyPlan(day: day)
        context.insert(plan)
        return plan
    }

    func save(_ draft: TaskDraft, taskID: UUID? = nil) throws {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw TaskServiceError.emptyTitle }
        try saveChanges {
            if let categoryID = draft.categoryID {
                let categories = try context.fetch(FetchDescriptor<TaskCategory>())
                guard categories.contains(where: { $0.id == categoryID }) else { throw TaskServiceError.invalidCategory }
            }
            let task: PlannerTask
            if let taskID {
                task = try self.task(id: taskID)
            } else {
                task = PlannerTask(title: title)
                context.insert(task)
            }
            let oldDay = task.plannedDay
            let newDay = draft.plannedDay
            var taskEntries = try entries(for: task.id)
            let oldPriority = taskEntries.first { $0.day == oldDay }?.priorityPosition != nil
            let changed = taskID == nil || task.title != title || oldDay != newDay ||
                task.dueDay != draft.dueDay || task.timeMinutes != draft.timeMinutes ||
                task.notes != draft.notes || task.categoryID != draft.categoryID ||
                (newDay != nil && oldPriority != draft.isPriority)
            if oldDay != newDay, let oldDay,
               let previous = taskEntries.first(where: { $0.day == oldDay }) {
                previous.status = (newDay == nil ? EntryStatus.removed : .moved).rawValue
                previous.destinationDay = newDay
                previous.priorityPosition = nil
            }
            task.title = title
            task.plannedDay = newDay
            task.dueDay = draft.dueDay
            task.timeMinutes = draft.timeMinutes
            task.notes = draft.notes
            task.categoryID = draft.categoryID
            if let newDay {
                let entry: DailyTaskEntry
                if let existing = taskEntries.first(where: { $0.day == newDay }) {
                    entry = existing
                } else {
                    entry = DailyTaskEntry(task: task, plan: try plan(for: newDay))
                    context.insert(entry)
                    taskEntries.append(entry)
                }
                entry.status = EntryStatus.planned.rawValue
                entry.destinationDay = nil
                if draft.isPriority {
                    let day = newDay
                    let entries = try context.fetch(FetchDescriptor<DailyTaskEntry>(
                        predicate: #Predicate { $0.day == day }
                    ))
                    let taken = Set(entries.filter {
                        $0.taskID != task.id && $0.status == EntryStatus.planned.rawValue
                    }.compactMap(\.priorityPosition))
                    guard let position = (1...3).first(where: { !taken.contains($0) }) else {
                        throw TaskServiceError.priorityLimit
                    }
                    entry.priorityPosition = entry.priorityPosition ?? position
                } else {
                    entry.priorityPosition = nil
                }
            }
            let now = Date.now
            let today = PlanningDay.key(for: now)
            if changed && (oldDay == today || newDay == today) {
                try PlanningActivityService(context: context).recordTodayInTransaction(now: now)
            }
        }
    }

    func setCompleted(_ completed: Bool, taskID: UUID) throws {
        try saveChanges {
            let task = try task(id: taskID)
            task.isCompleted = completed
            task.completedAt = completed ? .now : nil
        }
    }

    func moveToInbox(taskID: UUID) throws {
        let task = try task(id: taskID)
        var draft = TaskDraft(task: task, priority: false)
        draft.plannedDay = nil
        try save(draft, taskID: taskID)
    }

    func schedule(taskID: UUID, day: String?) throws {
        let task = try task(id: taskID)
        var draft = TaskDraft(task: task, priority: false)
        draft.plannedDay = day
        try save(draft, taskID: taskID)
    }

    func setPriority(_ priority: Bool, taskID: UUID) throws {
        let task = try task(id: taskID)
        try save(TaskDraft(task: task, priority: priority), taskID: taskID)
    }

    func delete(taskID: UUID) throws {
        try saveChanges {
            let task = try task(id: taskID)
            for entry in try entries(for: taskID) {
                entry.status = EntryStatus.deleted.rawValue
                entry.priorityPosition = nil
            }
            context.delete(task)
        }
    }

    func correctHistoryTitle(entryID: UUID, title: String) throws {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { throw TaskServiceError.emptyTitle }
        try saveChanges {
            let target = entryID
            var descriptor = FetchDescriptor<DailyTaskEntry>(predicate: #Predicate { $0.id == target })
            descriptor.fetchLimit = 1
            guard let entry = try context.fetch(descriptor).first else { throw TaskServiceError.missingRecord }
            entry.displayTitle = cleaned == entry.originalTitle ? nil : cleaned
        }
    }

    func saveNote(day: String, intention: String? = nil, reflection: String? = nil) throws {
        try saveChanges {
            let plan = try plan(for: day)
            let changed = (intention.map { $0 != plan.intention } ?? false) ||
                (reflection.map { $0 != plan.reflection } ?? false)
            if let intention { plan.intention = intention }
            if let reflection { plan.reflection = reflection }
            let now = Date.now
            if changed && day == PlanningDay.key(for: now) {
                try PlanningActivityService(context: context).recordTodayInTransaction(now: now)
            }
        }
    }

    func seedCategoriesIfNeeded() throws {
        let preferences = try context.fetch(FetchDescriptor<AppPreferences>())
        guard let preference = preferences.first, !preference.categoriesSeeded else { return }
        try saveChanges {
            if try context.fetch(FetchDescriptor<TaskCategory>()).isEmpty {
                for (index, name) in Self.suggestedCategoryNames.enumerated() {
                    context.insert(TaskCategory(name: name, sortOrder: index))
                }
            }
            preference.categoriesSeeded = true
        }
    }

    func saveCategory(name: String, id: UUID? = nil) throws {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { throw TaskServiceError.emptyTitle }
        try saveChanges {
            let categories = try context.fetch(FetchDescriptor<TaskCategory>())
            if let id {
                guard let category = categories.first(where: { $0.id == id }) else { throw TaskServiceError.missingRecord }
                category.name = cleaned
            } else {
                context.insert(TaskCategory(name: cleaned, sortOrder: (categories.map(\.sortOrder).max() ?? -1) + 1))
            }
        }
    }

    func deleteCategory(id: UUID) throws {
        try saveChanges {
            let categories = try context.fetch(FetchDescriptor<TaskCategory>())
            guard let category = categories.first(where: { $0.id == id }) else { throw TaskServiceError.missingRecord }
            for task in try context.fetch(FetchDescriptor<PlannerTask>()) where task.categoryID == id {
                task.categoryID = nil
            }
            context.delete(category)
        }
    }

    func reorderCategories(_ ids: [UUID]) throws {
        try saveChanges {
            let categories = try context.fetch(FetchDescriptor<TaskCategory>())
            for (index, id) in ids.enumerated() {
                categories.first(where: { $0.id == id })?.sortOrder = index
            }
        }
    }
}
