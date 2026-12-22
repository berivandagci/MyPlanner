import SwiftUI
import Observation

@MainActor
@Observable
final class PlannerFeedback {
    var errorMessage: String?
    var undoTaskID: UUID?
    var token = UUID()

    @discardableResult
    func perform(_ action: () throws -> Void) -> Bool {
        do {
            try action()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func offerUndo(for taskID: UUID) {
        undoTaskID = taskID
        token = UUID()
    }

    func undo(using service: TaskService) {
        guard let taskID = undoTaskID else { return }
        if perform({ try service.setCompleted(false, taskID: taskID) }) {
            undoTaskID = nil
        }
    }
}

struct PlannerErrorAlert: ViewModifier {
    @Environment(PlannerFeedback.self) private var feedback

    func body(content: Content) -> some View {
        content.alert("Couldn’t save", isPresented: Binding(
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
