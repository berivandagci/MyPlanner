//
//  ForgotPasswordView.swift
//  MyPlanner
//
//  Created by beri on 25.12.2026.
//

import SwiftUI

struct ForgotPasswordView: View {
    @State private var email = ""

    var onResetPassword: (String) -> Void
    var onBackToLogin: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Spacer()

                VStack(spacing: 12) {
                    Image(systemName: "lock.rotation")
                        .font(.system(size: 42))
                        .foregroundStyle(Color(red: 0.45, green: 0.58, blue: 0.49))

                    Text("Reset Password")
                        .font(.largeTitle.bold())

                    Text("Enter your email address and we'll send you a password reset link.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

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

                Button {
                    onResetPassword(
                        email.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                } label: {
                    Text("Send Reset Link")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 0.45, green: 0.58, blue: 0.49))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("Back to Sign In") {
                    onBackToLogin()
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color(red: 0.45, green: 0.58, blue: 0.49))

                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .navigationBarHidden(true)
        }
    }
}
