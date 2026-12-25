
import Foundation
import Supabase

@MainActor
@Observable
final class AuthViewModel {
    private let authService = AuthService()

    private(set) var isAuthenticated = false
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    func checkSession() {
        isAuthenticated = authService.isAuthenticated
    }

    func listenToAuthChanges() async {
        for await change in authService.authStateChanges {
            isAuthenticated = change.session != nil
        }
    }

    func signIn(email: String, password: String) async throws {
        try await authService.signIn(
            email: email,
            password: password
        )
    }

    func signUp(email: String, password: String) async throws {
        try await authService.signUp(
            email: email,
            password: password
        )
    }

    func signOut() async throws {
        try await authService.signOut()
    }

    func resetPassword(email: String) async throws {
        try await authService.resetPassword(email: email)
    }
}
