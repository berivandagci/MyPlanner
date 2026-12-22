import SwiftData

@Model
final class AppPreferences {
    var appearance: String

    init(appearance: String = "system") {
        self.appearance = appearance
    }
}
