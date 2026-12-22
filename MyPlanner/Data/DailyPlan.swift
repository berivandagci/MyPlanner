import Foundation
import SwiftData

@Model
final class DailyPlan {
    var id: UUID
    var day: String
    var intention: String
    var reflection: String

    init(day: String) {
        self.id = UUID()
        self.day = day
        self.intention = ""
        self.reflection = ""
    }
}

// Entries retain their task and plan identifiers even after a task is deleted.
@Model
final class DailyTaskEntry {
    var id: UUID
    var taskID: UUID
    var planID: UUID
    var day: String
    var originalTitle: String
    var displayTitle: String?
    var addedAt: Date
    var status: String
    var destinationDay: String?
    var priorityPosition: Int?

    init(task: PlannerTask, plan: DailyPlan) {
        self.id = UUID()
        self.taskID = task.id
        self.planID = plan.id
        self.day = plan.day
        self.originalTitle = task.title
        self.addedAt = .now
        self.status = EntryStatus.planned.rawValue
    }

    var title: String { displayTitle ?? originalTitle }
}

enum EntryStatus: String {
    case planned, moved, removed, deleted
}
