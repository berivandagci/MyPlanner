import SwiftUI
import Observation
import UIKit

@MainActor
@Observable
final class PlannerFeedback {
    var errorMessage: String?
    var undoTaskID: UUID?
    var undoTaskTitle: String?
    var token = UUID()

    @discardableResult
    func perform(failureMessage: String? = nil, _ action: () throws -> Void) -> Bool {
        do {
            try action()
            return true
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
                ?? failureMessage
                ?? "MyPlanner couldn’t complete this action. Please try again."
            return false
        }
    }

    func offerUndo(for taskID: UUID, title: String) {
        undoTaskID = taskID
        undoTaskTitle = title
        token = UUID()
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: "\(title) completed. Undo available.")
        }
    }

    func dismissUndo() {
        undoTaskID = nil
        undoTaskTitle = nil
    }

    func undo(using service: TaskService) {
        guard let taskID = undoTaskID else { return }
        if perform({ try service.setCompleted(false, taskID: taskID) }) {
            let title = undoTaskTitle ?? "Task"
            dismissUndo()
            if UIAccessibility.isVoiceOverRunning {
                UIAccessibility.post(notification: .announcement, argument: "\(title) reopened.")
            }
        }
    }
}

struct PlannerErrorAlert: ViewModifier {
    @Environment(PlannerFeedback.self) private var feedback

    func body(content: Content) -> some View {
        content.alert("Couldn’t complete action", isPresented: Binding(
            get: { feedback.errorMessage != nil },
            set: { if !$0 { feedback.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { feedback.errorMessage = nil }
        } message: {
            Text(feedback.errorMessage ?? "")
        }
    }
}

extension View {
    func plannerErrorAlert() -> some View { modifier(PlannerErrorAlert()) }
}
