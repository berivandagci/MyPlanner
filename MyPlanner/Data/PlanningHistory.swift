import Foundation
import SwiftData

// Storage only. The planning and recovery engine is introduced in Phase 3.
@Model
final class PlanningRecord {
    var id: UUID
    var day: String
    var activityAt: Date
    var timeZoneID: String

    init(day: String, activityAt: Date, timeZoneID: String) {
        self.id = UUID()
        self.day = day
        self.activityAt = activityAt
        self.timeZoneID = timeZoneID
    }
}

@Model
final class RecoveryRecord {
    var id: UUID
    var day: String
    var timeZoneID: String
    var streakID: UUID

    init(day: String, timeZoneID: String, streakID: UUID) {
        self.id = UUID()
        self.day = day
        self.timeZoneID = timeZoneID
        self.streakID = streakID
    }
}

@Model
final class DayEvaluation {
    var id: UUID
    var day: String
    var outcome: String
    var timeZoneID: String

    init(day: String, outcome: String, timeZoneID: String) {
        self.id = UUID()
        self.day = day
        self.outcome = outcome
        self.timeZoneID = timeZoneID
    }
}
