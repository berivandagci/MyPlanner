//
//  AuthenticationFlowView.swift
//  MyPlanner
//
//  Created by beri on 25.12.2026.
//


import SwiftUI

struct AuthenticationFlowView: View {
    @State private var viewModel = AuthViewModel()
    @State private var currentScreen: AuthScreen = .login

    var onContinueAsGuest: () -> Void
    var onAuthenticated: () -> Void

    enum AuthScreen {
        case login
        case signUp
        case forgotPassword
    }

    var body: some View {
        Group {
            switch currentScreen {
            case .login:
                LoginView(
                    viewModel: viewModel,
                    onSignUp: {
                        viewModel.clearError()
                        currentScreen = .signUp
                    },
                    onForgotPassword: {
                        viewModel.clearError()
                        currentScreen = .forgotPassword
                    },
                    onContinueAsGuest: onContinueAsGuest
                )

            case .signUp:
                SignUpView(
                    viewModel: viewModel,
                    onLogin: {
                        viewModel.clearError()
                        currentScreen = .login
                    }
                )

            case .forgotPassword:
                ForgotPasswordView(
                    viewModel: viewModel,
                    onBackToLogin: {
                        viewModel.clearError()
                        currentScreen = .login
                    }
                )
            }
        }
        .task {
            viewModel.checkSession()
        }
        .onChange(of: viewModel.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated {
                onAuthenticated()
            }
        }
    }
}
