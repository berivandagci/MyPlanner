import SwiftUI
import SwiftData
import UserNotifications
import UIKit
import UniformTypeIdentifiers

private struct DataOperationFeedback {
    let title: String
    let message: String
}

struct PlannerSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(PlannerFeedback.self) private var feedback
    @Environment(ReminderState.self) private var reminders
    @Query private var preferences: [AppPreferences]
    @State private var exporting = false
    @State private var exportDocument: PlannerExportDocument?
    @State private var confirmingDeletion = false
    @State private var preparingExport = false
    @State private var dataFeedback: DataOperationFeedback?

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
            .listRowBackground(PlannerStyle.surface)
            Section("Planning") {
                Toggle("Show planning suggestions", isOn: guidance)
                NavigationLink("Categories") { CategorySettingsView() }
            }
            .listRowBackground(PlannerStyle.surface)
            ReminderSettingsSection()
            Section("Data") {
                Button("Export Data", systemImage: "square.and.arrow.up") {
                    prepareExport()
                }
                Button("Delete All Data", role: .destructive) { confirmingDeletion = true }
                    .disabled(reminders.busy)
                if preparingExport { ProgressView("Preparing JSON export…") }
            }
            .listRowBackground(PlannerStyle.surface)
            .disabled(preparingExport)
            Section("About") {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
            }
            .listRowBackground(PlannerStyle.surface)
        }
        .scrollContentBackground(.hidden)
        .background(PlannerStyle.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json,
                      defaultFilename: "MyPlanner-\(PlanningDay.key())") { result in
            switch result {
            case .success:
                dataFeedback = DataOperationFeedback(title: "Export complete", message: "Your JSON archive was saved.")
            case let .failure(error):
                if (error as? CocoaError)?.code != .userCancelled {
                    dataFeedback = DataOperationFeedback(title: "Export failed", message: "The archive couldn’t be saved. Please try again.")
                }
            }
            exportDocument = nil
        }
        .confirmationDialog("Permanently delete all MyPlanner data?", isPresented: $confirmingDeletion,
                            titleVisibility: .visible) {
            Button("Delete All Data", role: .destructive) {
                deleteData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Tasks, plans, reflections and planning history will be permanently removed. This cannot be undone.")
        }
        .alert(dataFeedback?.title ?? "", isPresented: Binding(
            get: { dataFeedback != nil },
            set: { if !$0 { dataFeedback = nil } }
        )) {
            Button("OK", role: .cancel) { dataFeedback = nil }
        } message: {
            Text(dataFeedback?.message ?? "")
        }
    }

    private func prepareExport() {
        guard !preparingExport else { return }
        preparingExport = true
        let container = modelContext.container
        Task { @MainActor in
            defer { preparingExport = false }
            do {
                let data = try await Task.detached(priority: .userInitiated) {
                    let exporter = PlannerArchiveExporter(modelContainer: container)
                    return try await exporter.export()
                }.value
                exportDocument = PlannerExportDocument(data: data)
                exporting = true
            } catch {
                dataFeedback = DataOperationFeedback(title: "Export failed", message: "MyPlanner couldn’t prepare your JSON archive. Please try again.")
            }
        }
    }

    private func deleteData() {
        guard !reminders.busy else {
            dataFeedback = DataOperationFeedback(title: "Deletion unavailable", message: "Please wait for the reminder update to finish, then try again.")
            return
        }
        do {
            try DataManagementService(context: modelContext).deleteAll()
            dataFeedback = DataOperationFeedback(title: "Data deleted", message: "Your data was deleted and the default categories were restored.")
        } catch {
            dataFeedback = DataOperationFeedback(title: "Deletion failed", message: "MyPlanner couldn’t finish deleting your data. Please try again.")
        }
    }
}

private struct ReminderSettingsSection: View {
    @Environment(\.modelContext) private var context
    @Environment(ReminderState.self) private var reminders
    @Environment(\.openURL) private var openURL
    @Query private var preferences: [AppPreferences]

    var body: some View {
        Section("Reminders") {
            Toggle("Daily planning reminder", isOn: Binding(
                get: { preferences.first?.remindersEnabled ?? false },
                set: { enabled in
                    Task { await reminders.setEnabled(enabled, context: context) }
                }
            ))
            .disabled(reminders.busy)
            if let preference = preferences.first, preference.remindersEnabled {
                DatePicker("Reminder time", selection: Binding(
                    get: {
                        Calendar.current.date(bySettingHour: preference.reminderMinutes / 60,
                                              minute: preference.reminderMinutes % 60, second: 0, of: .now) ?? .now
                    },
                    set: { date in
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                        let minutes = (parts.hour ?? 9) * 60 + (parts.minute ?? 0)
                        Task { await reminders.setTime(minutes, context: context) }
                    }
                ), displayedComponents: .hourAndMinute)
                .disabled(reminders.busy)
            }
            if reminders.authorization == .denied {
                Text("Notifications are blocked in iOS Settings. Daily reminders are paused until permission is restored.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Open iOS Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            } else if reminders.authorization == .notDetermined {
                Text("MyPlanner will ask for notification permission when you enable reminders.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if let status = reminders.authorization, ReminderService.canNotify(status) {
                Text("Notification permission is granted.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let error = reminders.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Retry reminder setup") {
                    Task { await reminders.refresh(context: context) }
                }
                .disabled(reminders.busy)
            }
        }
        .listRowBackground(PlannerStyle.surface)
        .task {
            await reminders.refresh(context: context)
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
                    Text(category.name).foregroundStyle(PlannerStyle.text)
                }
                .listRowBackground(PlannerStyle.surface)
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
            .listRowBackground(PlannerStyle.surface)
        }
        .scrollContentBackground(.hidden)
        .background(PlannerStyle.background)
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
