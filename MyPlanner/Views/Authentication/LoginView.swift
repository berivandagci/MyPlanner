
import SwiftUI

struct LoginView: View {
    @Bindable var viewModel: AuthViewModel

    var onSignUp: () -> Void
    var onForgotPassword: () -> Void
    var onContinueAsGuest: () -> Void

    @State private var email = ""
    @State private var password = ""
    @State private var isPasswordVisible = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Spacer()

                VStack(spacing: 10) {
                    Image(systemName: "leaf")
                        .font(.system(size: 42))
                        .foregroundStyle(Color(red: 0.45, green: 0.58, blue: 0.49))

                    Text("Welcome back")
                        .font(.largeTitle.bold())

                    Text("Sign in to continue your planning journey.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Email")
                            .font(.subheadline.weight(.medium))

                        TextField("Enter your email", text: $email)
                            .keyboardType(.emailAddress)
                            .textContentType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding()
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Password")
                            .font(.subheadline.weight(.medium))

                        HStack {
                            Group {
                                if isPasswordVisible {
                                    TextField("Enter your password", text: $password)
                                } else {
                                    SecureField("Enter your password", text: $password)
                                }
                            }
                            .textContentType(.password)

                            Button {
                                isPasswordVisible.toggle()
                            } label: {
                                Image(systemName: isPasswordVisible ? "eye.slash" : "eye")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    HStack {
                        Spacer()

                        Button("Forgot password?") {
                            onForgotPassword()
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                VStack(spacing: 16) {
                    Button {
                        Task {
                            do {
                                try await viewModel.signIn(
                                    email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                                    password: password
                                )
                            } catch {
                                // Error is displayed through the ViewModel.
                            }
                        }
                    } label: {
                        HStack {
                            if viewModel.isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Sign In")
                            }
                        }
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 0.45, green: 0.58, blue: 0.49))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .disabled(
                        email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                        password.isEmpty ||
                        viewModel.isLoading
                    )

                    HStack(spacing: 5) {
                        Text("Don't have an account?")
                            .foregroundStyle(.secondary)

                        Button("Sign up") {
                            onSignUp()
                        }
                        .fontWeight(.semibold)
                        .foregroundStyle(Color(red: 0.45, green: 0.58, blue: 0.49))
                    }
                    .font(.footnote)
                }

                Spacer()

                Button {
                    onContinueAsGuest()
                } label: {
                    Text("Continue as Guest")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .navigationBarHidden(true)
        }
    }
}
