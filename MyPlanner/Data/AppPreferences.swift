import SwiftData

@Model
final class AppPreferences {
    var appearance: String
    var categoriesSeeded: Bool = false
    var lastObservedTimeZoneID: String?
    var showsPlanningGuidance: Bool = true
    var deferredReviewDay: String?
    var onboardingCompleted: Bool = false
    var remindersEnabled: Bool = false
    var reminderMinutes: Int = 540

    init(appearance: String = "system") {
        self.appearance = appearance
    }
}
