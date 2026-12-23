import SwiftUI
import SwiftData
import UserNotifications
import UIKit
import UniformTypeIdentifiers

struct PlannerSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(PlannerFeedback.self) private var feedback
    @Query private var preferences: [AppPreferences]
    @State private var exporting = false
    @State private var exportDocument: PlannerExportDocument?
    @State private var confirmingDeletion = false

    private var appearance: Binding<String> {
        Binding(
            get: { preferences.first?.appearance ?? "system" },
            set: { value in
                guard let preference = preferences.first else { return }
                preference.appearance = value
                feedback.perform { try modelContext.save() }
            }
        )
    }

    private var guidance: Binding<Bool> {
        Binding(
            get: { preferences.first?.showsPlanningGuidance ?? true },
            set: { value in
                guard let preference = preferences.first else { return }
                preference.showsPlanningGuidance = value
                feedback.perform { try modelContext.save() }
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
            Section("Planning") {
                Toggle("Show planning suggestions", isOn: guidance)
                NavigationLink("Categories") { CategorySettingsView() }
            }
            ReminderSettingsSection()
            Section("Data") {
                Button("Export Data", systemImage: "square.and.arrow.up") {
                    if feedback.perform({
                        exportDocument = PlannerExportDocument(data: try DataManagementService(context: modelContext).export())
                    }) {
                        exporting = true
                    }
                }
                Button("Delete All Data", role: .destructive) { confirmingDeletion = true }
            }
            Section("About") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json,
                      defaultFilename: "MyPlanner-\(PlanningDay.key())") { result in
            if case let .failure(error) = result, (error as? CocoaError)?.code != .userCancelled {
                feedback.errorMessage = error.localizedDescription
            }
        }
        .confirmationDialog("Permanently delete all MyPlanner data?", isPresented: $confirmingDeletion,
                            titleVisibility: .visible) {
            Button("Delete All Data", role: .destructive) {
                feedback.perform { try DataManagementService(context: modelContext).deleteAll() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Tasks, plans, reflections and planning history will be permanently removed. This cannot be undone.")
        }
    }
}

private struct ReminderSettingsSection: View {
    @Environment(\.modelContext) private var context
    @Environment(PlannerFeedback.self) private var feedback
    @Environment(\.openURL) private var openURL
    @Query private var preferences: [AppPreferences]
    @State private var authorization: UNAuthorizationStatus = .notDetermined
    @State private var busy = false

    private var service: ReminderService { ReminderService(context: context) }

    var body: some View {
        Section("Reminders") {
            Toggle("Daily planning reminder", isOn: Binding(
                get: { preferences.first?.remindersEnabled ?? false },
                set: { enabled in
                    guard let preference = preferences.first else { return }
                    if enabled {
                        run {
                            _ = try await service.enable(preference: preference)
                            authorization = await service.authorizationStatus()
                        }
                    } else {
                        feedback.perform { try service.disable(preference: preference) }
                    }
                }
            ))
            .disabled(busy)
            if let preference = preferences.first, preference.remindersEnabled {
                DatePicker("Reminder time", selection: Binding(
                    get: {
                        Calendar.current.date(bySettingHour: preference.reminderMinutes / 60,
                                              minute: preference.reminderMinutes % 60, second: 0, of: .now) ?? .now
                    },
                    set: { date in
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                        let minutes = (parts.hour ?? 9) * 60 + (parts.minute ?? 0)
                        run { try await service.updateTime(minutes, preference: preference) }
                    }
                ), displayedComponents: .hourAndMinute)
                .disabled(busy)
            }
            if authorization == .denied {
                Text("Notifications are disabled for MyPlanner in iOS Settings.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Open iOS Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        }
        .task {
            authorization = await service.authorizationStatus()
            if authorization == .denied, let preference = preferences.first, preference.remindersEnabled {
                feedback.perform { try service.disable(preference: preference) }
            }
        }
    }

    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do { try await action() }
            catch { feedback.errorMessage = error.localizedDescription }
        }
    }
}

struct CategorySettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(PlannerFeedback.self) private var feedback
    @Query(sort: \TaskCategory.sortOrder) private var categories: [TaskCategory]
    @State private var editingID: UUID?
    @State private var name = ""
    @State private var showingEditor = false
    @State private var deletingID: UUID?

    private var service: TaskService { TaskService(context: context) }

    var body: some View {
        List {
            ForEach(categories, id: \.id) { category in
                Button {
                    editingID = category.id
                    name = category.name
                    showingEditor = true
                } label: {
                    Text(category.name).foregroundStyle(.primary)
                }
                .swipeActions {
                    Button("Remove", role: .destructive) { deletingID = category.id }
                }
            }
            .onMove { offsets, destination in
                var ids = categories.map(\.id)
                ids.move(fromOffsets: offsets, toOffset: destination)
                feedback.perform { try service.reorderCategories(ids) }
            }
            Button("Add category", systemImage: "plus") {
                editingID = nil
                name = ""
                showingEditor = true
            }
        }
        .navigationTitle("Categories")
        .toolbar { EditButton() }
        .alert(editingID == nil ? "Add category" : "Rename category", isPresented: $showingEditor) {
            TextField("Category name", text: $name)
            Button("Save") { feedback.perform { try service.saveCategory(name: name, id: editingID) } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Remove this category?", isPresented: Binding(
            get: { deletingID != nil },
            set: { if !$0 { deletingID = nil } }
        )) {
            Button("Remove category", role: .destructive) {
                if let id = deletingID { feedback.perform { try service.deleteCategory(id: id) } }
                deletingID = nil
            }
            Button("Cancel", role: .cancel) { deletingID = nil }
        } message: {
            Text("Tasks will be kept without this category.")
        }
        .plannerErrorAlert()
    }
}
