import SwiftUI
import SwiftData

struct PlannerSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(PlannerFeedback.self) private var feedback
    @Query private var preferences: [AppPreferences]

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
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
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
