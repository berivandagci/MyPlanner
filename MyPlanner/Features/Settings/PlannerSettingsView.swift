import SwiftUI
import SwiftData

struct PlannerSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [AppPreferences]

    private var appearance: Binding<String> {
        Binding(
            get: { preferences.first?.appearance ?? "system" },
            set: { value in
                guard let preference = preferences.first else { return }
                preference.appearance = value
                try? modelContext.save()
            }
        )
    }

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: appearance) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}
