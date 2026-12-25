
import SwiftUI

struct SignUpView: View {
    @Bindable var viewModel: AuthViewModel

    var onLogin: () -> Void

    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var isPasswordVisible = false

    private var passwordsMatch: Bool {
        password == confirmPassword
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 26) {
                Spacer()

                VStack(spacing: 10) {
                    Image(systemName: "leaf")
                        .font(.system(size: 42))
                        .foregroundStyle(Color(red: 0.45, green: 0.58, blue: 0.49))

                    Text("Create Account")
                        .font(.largeTitle.bold())

                    Text("Create an account to keep your plans in sync.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 16) {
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

                        Group {
                            if isPasswordVisible {
                                TextField("Create a password", text: $password)
                            } else {
                                SecureField("Create a password", text: $password)
                            }
                        }
                        .textContentType(.newPassword)
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Confirm Password")
                            .font(.subheadline.weight(.medium))

                        SecureField("Confirm your password", text: $confirmPassword)
                            .textContentType(.newPassword)
                            .padding()
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    Toggle("Show password", isOn: $isPasswordVisible)
                        .font(.footnote)
                        .tint(Color(red: 0.45, green: 0.58, blue: 0.49))

                    if !confirmPassword.isEmpty && !passwordsMatch {
                        Text("Passwords do not match.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                VStack(spacing: 16) {
                    Button {
                        Task {
                            do {
                                try await viewModel.signUp(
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
                                Text("Create Account")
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
                        !passwordsMatch ||
                        viewModel.isLoading
                    )

                    HStack(spacing: 5) {
                        Text("Already have an account?")
                            .foregroundStyle(.secondary)

                        Button("Sign in") {
                            onLogin()
                        }
                        .fontWeight(.semibold)
                        .foregroundStyle(Color(red: 0.45, green: 0.58, blue: 0.49))
                    }
                    .font(.footnote)
                }

                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .navigationBarHidden(true)
        }
    }
}
