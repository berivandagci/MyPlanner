//
//  AuthViewModel.swift
//  MyPlanner
//
//  Created by beri on 25.12.2026.
//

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
    
}

