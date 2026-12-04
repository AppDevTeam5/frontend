import SwiftUI

struct SignInView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var submitting = false
    @State private var message: String?

    var body: some View {
        Form {
            TextField("Email", text: $email)
                .keyboardType(.emailAddress).textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Password", text: $password)
            HStack(spacing: 24) {
                Button("Sign in") { submit(register: false) }
                Button("Register") { submit(register: true) }
            }
            .buttonStyle(.borderless)
            .tint(.blue)
            .disabled(submitting || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)
            if let message { Text(message) }
        }
    }

    private func submit(register: Bool) {
        guard !submitting else { return }
        submitting = true
        message = nil
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            defer { submitting = false }
            do {
                if register {
                    try await NetworkManager.shared.register(email: email, password: password)
                } else {
                    try await NetworkManager.shared.login(email: email, password: password)
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
