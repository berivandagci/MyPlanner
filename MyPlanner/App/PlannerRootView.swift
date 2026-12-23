import SwiftUI
import SwiftData
import UIKit
import Combine

struct PlannerRootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var ready = false
    @State private var initializationFailed = false

    var body: some View {
        Group {
            if ready {
                PlannerMainView()
            } else if initializationFailed {
                ContentUnavailableView {
                    Label("Couldn’t prepare MyPlanner", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("Your local data has been kept. Please try again.")
                } actions: {
                    Button("Try again") { prepareStore() }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView("Preparing MyPlanner…")
            }
        }
        .task {
            if !ready && !initializationFailed { prepareStore() }
        }
    }

    private func prepareStore() {
        do {
            if try modelContext.fetch(FetchDescriptor<AppPreferences>()).isEmpty {
                modelContext.insert(AppPreferences())
                try modelContext.save()
            }
            try TaskService(context: modelContext).seedCategoriesIfNeeded()
            try PlanningActivityService(context: modelContext).reconcile()
            initializationFailed = false
            ready = true
        } catch {
            modelContext.rollback()
            initializationFailed = true
        }
    }
}

private struct PlannerMainView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var preferences: [AppPreferences]
    @State private var showingSettings = false
    @State private var feedback = PlannerFeedback()
    @State private var reminders = ReminderState()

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
                        .accessibilityLabel("Undo completion of \(feedback.undoTaskTitle ?? "task")")
                        .accessibilityHint("Reopens the task.")
                }
                .accessibilityElement(children: .contain)
                .padding(16)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 20)
                .padding(.bottom, 56)
            }
        }
        .task(id: feedback.token) {
            guard feedback.undoTaskID != nil else { return }
            let duration = UIAccessibility.isVoiceOverRunning ? 20 : 5
            do {
                try await Task.sleep(for: .seconds(duration))
                if !Task.isCancelled { feedback.dismissUndo() }
            } catch {
                // A newer Undo notification replaces this one.
            }
        }
        .plannerErrorAlert()
        .alert("Daily reminder unavailable", isPresented: Binding(
            get: { reminders.errorMessage != nil && !showingSettings },
            set: { if !$0 { reminders.clearError() } }
        )) {
            Button("OK", role: .cancel) { reminders.clearError() }
        } message: {
            Text(reminders.errorMessage ?? "")
        }
        .fullScreenCover(isPresented: Binding(
            get: { !showingSettings && (preferences.first.map { !$0.onboardingCompleted } ?? false) },
            set: { _ in }
        )) {
            OnboardingView {
                guard let preference = preferences.first else { return }
                preference.onboardingCompleted = true
                do {
                    try modelContext.save()
                } catch {
                    modelContext.rollback()
                    feedback.errorMessage = "Your onboarding preference couldn’t be saved. Please try again."
                }
            }
            .plannerErrorAlert()
            .environment(feedback)
            .preferredColorScheme(colorScheme)
        }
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
            .environment(reminders)
            .preferredColorScheme(colorScheme)
        }
        .task {
            await reminders.refresh(context: modelContext)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                reconcilePlanningHistory()
                Task { await reminders.refresh(context: modelContext) }
            }
        }
        .onChange(of: preferences.first?.onboardingCompleted) { _, completed in
            if completed == false { showingSettings = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            reconcilePlanningHistory()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            reconcilePlanningHistory()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            reconcilePlanningHistory()
        }
        .environment(feedback)
        .environment(reminders)
    }

    private func reconcilePlanningHistory() {
        feedback.perform(failureMessage: "Planning history couldn’t be updated. Please reopen MyPlanner to try again.") {
            try PlanningActivityService(context: modelContext).reconcile()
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
