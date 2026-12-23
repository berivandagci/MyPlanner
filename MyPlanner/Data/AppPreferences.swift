import SwiftData

@Model
final class AppPreferences {
    var appearance: String
    var categoriesSeeded: Bool = false
    var lastObservedTimeZoneID: String?
    var showsPlanningGuidance: Bool = true
    var deferredReviewDay: String?

    init(appearance: String = "system") {
        self.appearance = appearance
    }
}
