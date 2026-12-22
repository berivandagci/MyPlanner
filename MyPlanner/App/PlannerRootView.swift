import SwiftUI
import SwiftData

struct PlannerRootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [AppPreferences]
    @State private var showingSettings = false
    @State private var feedback = PlannerFeedback()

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
        .overlay(alignment: .bottom) {
            if feedback.undoTaskID != nil {
                HStack {
                    Text("Task completed")
                    Spacer()
                    Button("Undo") { feedback.undo(using: TaskService(context: modelContext)) }
                        .fontWeight(.semibold)
                }
                .padding(16)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 20)
                .padding(.bottom, 56)
            }
        }
        .task(id: feedback.token) {
            guard feedback.undoTaskID != nil else { return }
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { feedback.undoTaskID = nil }
        }
        .plannerErrorAlert()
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
            .plannerErrorAlert()
            .environment(feedback)
        }
        .task {
            if preferences.isEmpty {
                modelContext.insert(AppPreferences())
                try? modelContext.save()
            }
            feedback.perform { try TaskService(context: modelContext).seedCategoriesIfNeeded() }
        }
        .environment(feedback)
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
