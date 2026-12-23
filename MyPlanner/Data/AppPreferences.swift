import SwiftData

@Model
final class AppPreferences {
    var appearance: String
    var categoriesSeeded: Bool = false
    var lastObservedTimeZoneID: String?

    init(appearance: String = "system") {
        self.appearance = appearance
    }
}
