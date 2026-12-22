import SwiftUI
import SwiftData

struct PlannerRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [AppPreferences]
    @State private var showingSettings = false

    private var colorScheme: ColorScheme? {
        switch preferences.first?.appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some View {
        TabView {
            tabPage { TodayView() }
                .tabItem { Label("Today", systemImage: "sun.max") }
            tabPage { TasksView() }
                .tabItem { Label("Tasks", systemImage: "checklist") }
            tabPage { PlannerCalendarView() }
                .tabItem { Label("Calendar", systemImage: "calendar") }
            tabPage { InsightsView() }
                .tabItem { Label("Insights", systemImage: "chart.bar.xaxis") }
        }
        .tint(PlannerStyle.sage)
        .preferredColorScheme(colorScheme)
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                PlannerSettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingSettings = false }
                        }
                    }
            }
            .tint(PlannerStyle.sage)
        }
        .task {
            if preferences.isEmpty {
                modelContext.insert(AppPreferences())
                try? modelContext.save()
            }
        }
    }

    private func tabPage<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Settings", systemImage: "gearshape") { showingSettings = true }
                            .labelStyle(.iconOnly)
                    }
                }
        }
    }
}
