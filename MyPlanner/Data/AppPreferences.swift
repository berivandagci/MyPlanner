import SwiftData

@Model
final class AppPreferences {
    var appearance: String
    var categoriesSeeded: Bool = false

    init(appearance: String = "system") {
        self.appearance = appearance
    }
}
