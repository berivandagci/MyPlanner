
import Foundation
import Supabase

@MainActor
final class AuthService {
    private let client = SupabaseConfig.client

    var currentSession: Session? {
        client.auth.currentSession
    }

    var isAuthenticated: Bool {
        currentSession != nil
    }

    var authStateChanges: AsyncStream<(event: AuthChangeEvent, session: Session?)> {
        client.auth.authStateChanges
    }

    func signUp(email: String, password: String) async throws {
        try await client.auth.signUp(
            email: email,
            password: password
        )
    }

    func signIn(email: String, password: String) async throws {
        try await client.auth.signIn(
            email: email,
            password: password
        )
    }

    func signOut() async throws {
        try await client.auth.signOut()
    }

    func resetPassword(email: String) async throws {
        try await client.auth.resetPasswordForEmail(
            email
        )
    }
}
