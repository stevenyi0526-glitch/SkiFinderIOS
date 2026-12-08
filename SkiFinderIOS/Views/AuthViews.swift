import SwiftUI

/// Light client-side email check so typos (spaces, missing @/domain) get a
/// friendly localized message instead of the backend's raw HTTP 422.
func isValidEmail(_ raw: String) -> Bool {
    let e = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !e.isEmpty, !e.contains(" ") else { return false }
    let pattern = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
    return NSPredicate(format: "SELF MATCHES %@", pattern).evaluate(with: e)
}

struct LoginView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var language: LanguageManager
    @Environment(\.dismiss) var dismiss

    @State private var email = ""
    @State private var password = ""
    @State private var error: String?
    @State private var loading = false
    @State private var showForgot = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(language.t("auth.welcomeBack")).font(.title2.bold())
                    Text(language.t("auth.loginSubtitle")).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Section {
                TextField(language.t("auth.email"), text: $email)
                    .textInputAutocapitalization(.never).keyboardType(.emailAddress)
                SecureField(language.t("auth.password"), text: $password)
                HStack {
                    Spacer()
                    // No self-service reset endpoint exists — resets go through
                    // support (same instruction as skifinder.ai/support).
                    Button(language.t("auth.forgotPassword")) { showForgot = true }
                        .font(.footnote)
                }
            }
            if let err = error { Section { Text(err).foregroundStyle(.red) } }
            Section {
                Button {
                    Task { await submit() }
                } label: {
                    HStack { if loading { ProgressView().padding(.trailing, 4) }; Text(language.t("auth.login")) }
                }.disabled(loading || email.isEmpty || password.count < 6)
            }
            Section {
                HStack {
                    Text(language.t("auth.noAccount")).foregroundStyle(.secondary)
                    NavigationLink(value: AppRoute.register) { Text(language.t("auth.createOne")) }
                }
            }
        }
        .navigationTitle(language.t("auth.login"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        .alert(language.t("auth.forgotPassword"), isPresented: $showForgot) {
            Button(language.t("auth.contactSupport")) {
                if let u = URL(string: "mailto:steven.yi@airease.ai?subject=SkiFinder%20Password%20Reset") {
                    openURL(u)
                }
            }
            Button(language.t("common.cancel"), role: .cancel) { }
        } message: {
            Text(language.t("auth.forgotPasswordDesc"))
        }
    }

    private func submit() async {
        loading = true; error = nil
        defer { loading = false }
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidEmail(cleanEmail) else { error = language.t("auth.invalidEmail"); return }
        do {
            try await auth.login(email: cleanEmail, password: password)
            dismiss()
        } catch let e as APIError {
            // Localize the backend's English "Invalid credentials" (401).
            error = e.status == 401 ? language.t("auth.invalidCredentials") : e.errorDescription
        } catch let e {
            error = e.localizedDescription
        }
    }
}

struct RegisterView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var language: LanguageManager
    @Environment(\.dismiss) var dismiss

    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var error: String?
    @State private var loading = false

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(language.t("auth.createAccount")).font(.title2.bold())
                    Text(language.t("auth.registerSubtitle")).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Section {
                TextField(language.t("auth.name"), text: $name)
                TextField(language.t("auth.email"), text: $email)
                    .textInputAutocapitalization(.never).keyboardType(.emailAddress)
                SecureField(language.t("auth.password"), text: $password)
                Text(language.t("auth.passwordHint")).font(.caption).foregroundStyle(.secondary)
            }
            if let err = error { Section { Text(err).foregroundStyle(.red) } }
            Section {
                Button {
                    Task { await submit() }
                } label: {
                    HStack { if loading { ProgressView().padding(.trailing, 4) }; Text(language.t("auth.createAccount")) }
                }.disabled(loading || email.isEmpty || password.count < 6)
            }
            Section {
                HStack {
                    Text(language.t("auth.haveAccount")).foregroundStyle(.secondary)
                    NavigationLink(value: AppRoute.login) { Text(language.t("auth.login")) }
                }
            }
        }
        .navigationTitle(language.t("auth.register"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
    }

    private func submit() async {
        loading = true; error = nil
        defer { loading = false }
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidEmail(cleanEmail) else { error = language.t("auth.invalidEmail"); return }
        // Reject whitespace in passwords — six spaces used to register fine.
        if password.contains(where: { $0.isWhitespace }) {
            error = language.t("auth.passwordNoSpaces"); return
        }
        if password.count < 6 { error = language.t("auth.passwordTooShort"); return }
        do {
            try await auth.register(email: cleanEmail, password: password,
                                    name: name.trimmingCharacters(in: .whitespacesAndNewlines))
            dismiss()
        } catch let e as APIError {
            error = e.errorDescription
        } catch let e {
            error = e.localizedDescription
        }
    }
}
