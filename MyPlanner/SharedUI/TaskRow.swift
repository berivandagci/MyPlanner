import SwiftUI
import SwiftData

struct TaskRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var context
    @Environment(PlannerFeedback.self) private var feedback
    let task: PlannerTask
    let onEdit: () -> Void
    var priorityAction: (() -> Void)? = nil
    var isPriority = false
    var showPlannedDay = false
    @State private var confirmingDelete = false

    private var service: TaskService { TaskService(context: context) }

    var body: some View {
        Group {
            if dynamicTypeSize >= .xxxLarge {
                VStack(alignment: .leading, spacing: 4) {
                    titleButton
                    HStack {
                        completionButton
                        Spacer(minLength: 0)
                        actionsMenu
                    }
                }
            } else {
                HStack(spacing: 12) {
                    completionButton
                    titleButton
                    actionsMenu
                }
            }
        }
        .confirmationDialog("Delete this task?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete task", role: .destructive) {
                feedback.perform { try service.delete(taskID: task.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Historical planning entries will be kept.")
        }
    }

    private var completionButton: some View {
            Button {
                if feedback.perform(failureMessage: "The task status couldn’t be updated. Please try again.", {
                    try service.setCompleted(!task.isCompleted, taskID: task.id)
                }),
                   task.isCompleted {
                    feedback.offerUndo(for: task.id, title: task.title)
                }
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(PlannerStyle.sage)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? "Reopen \(task.title)" : "Complete \(task.title)")
            .accessibilityValue(task.isCompleted ? "Completed" : "Not completed")
            .accessibilityHint(task.isCompleted ? "Marks this task as open." : "Marks this task as completed.")
    }

    private var titleButton: some View {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.title)
                        .foregroundStyle(PlannerStyle.text)
                        .strikethrough(task.isCompleted)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                    if showPlannedDay, let day = task.plannedDay {
                        Text(PlanningDay.label(for: day))
                            .font(.caption)
                            .foregroundStyle(PlannerStyle.secondaryText)
                    }
                    if let minutes = task.timeMinutes,
                       let time = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) {
                        Text(time, format: .dateTime.hour().minute())
                            .font(.caption)
                            .foregroundStyle(PlannerStyle.secondaryText)
                    }
                    if let day = task.dueDay {
                        Text("Due \(PlanningDay.label(for: day))")
                            .font(.caption)
                            .foregroundStyle(PlannerStyle.secondaryText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens task details")
    }

    private var actionsMenu: some View {
            Menu {
                Button("Edit", systemImage: "pencil", action: onEdit)
                if let priorityAction {
                    Button(isPriority ? "Remove priority" : "Make priority", systemImage: "star", action: priorityAction)
                }
                if task.plannedDay != nil {
                    Button("Move to Inbox", systemImage: "tray") {
                        feedback.perform { try service.moveToInbox(taskID: task.id) }
                    }
                }
                Button("Delete task", systemImage: "trash", role: .destructive) { confirmingDelete = true }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Task actions")
    }
}
