import Foundation
import SwiftData

@Model
final class PlannerTask {
    var id: UUID
    var title: String
    var plannedDay: String?
    var dueDay: String?
    var timeMinutes: Int?
    var notes: String
    var categoryID: UUID?
    var isCompleted: Bool
    var completedAt: Date?

    init(title: String) {
        self.id = UUID()
        self.title = title
        self.notes = ""
        self.isCompleted = false
    }
}

@Model
final class TaskCategory {
    var id: UUID
    var name: String
    var sortOrder: Int

    init(name: String, sortOrder: Int) {
        self.id = UUID()
        self.name = name
        self.sortOrder = sortOrder
    }
}
