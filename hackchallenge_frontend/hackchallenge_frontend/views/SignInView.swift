import SwiftUI

struct SignInView: View {
    @State private var registering = false
    @State private var email = ""
    @State private var password = ""
    @State private var name = ""
    @State private var birthMonth: Int?
    @State private var birthDay: Int?
    @State private var submitting = false
    @State private var message: String?

    private let calendar = Calendar(identifier: .gregorian)

    private var daysInMonth: Int {
        guard let birthMonth,
              let date = calendar.date(from: DateComponents(year: 2000, month: birthMonth)),
              let days = calendar.range(of: .day, in: .month, for: date) else { return 0 }
        return days.count
    }

    private var canSubmit: Bool {
        guard !submitting, !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !password.isEmpty else { return false }
        if !registering { return true }
        guard let birthDay, birthDay > 0, birthDay <= daysInMonth else { return false }
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            Section {
                Picker("Account action", selection: $registering) {
                    Text("Sign in").tag(false)
                    Text("Create account").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: registering) { message = nil }

                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Password", text: $password)
                    .textContentType(registering ? .newPassword : .password)
            }
            .disabled(submitting)

            if registering {
                Section("Profile") {
                    TextField("Name", text: $name)
                        .textContentType(.name)
                    Picker("Birth month", selection: $birthMonth) {
                        Text("Choose month").tag(nil as Int?)
                        ForEach(calendar.standaloneMonthSymbols.indices, id: \.self) { index in
                            Text(calendar.standaloneMonthSymbols[index]).tag(index + 1)
                        }
                    }
                    .onChange(of: birthMonth) {
                        if let birthDay, birthDay > daysInMonth { self.birthDay = nil }
                    }
                    Picker("Birth day", selection: $birthDay) {
                        Text("Choose day").tag(nil as Int?)
                        ForEach(0..<daysInMonth, id: \.self) { index in
                            Text((index + 1).formatted()).tag(index + 1)
                        }
                    }
                    .disabled(birthMonth == nil)
                }
                .disabled(submitting)
            }

            Section {
                Button(registering ? "Create account" : "Sign in") { submit() }
                    .disabled(!canSubmit)
                if submitting { ProgressView() }
                if let message { Text(message).foregroundStyle(.secondary) }
            }
        }
    }

    private func submit() {
        guard canSubmit else { return }
        submitting = true
        message = nil
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            defer { submitting = false }
            do {
                if registering {
                    guard let birthMonth, let birthDay else { return }
                    try await NetworkManager.shared.register(
                        email: trimmedEmail, password: password,
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        birthMonth: birthMonth, birthDay: birthDay
                    )
                } else {
                    try await NetworkManager.shared.login(email: trimmedEmail, password: password)
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
