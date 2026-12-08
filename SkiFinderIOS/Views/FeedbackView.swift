import SwiftUI

struct FeedbackView: View {
    @EnvironmentObject var language: LanguageManager

    @State private var type = "issue"
    @State private var title = ""
    @State private var desc = ""
    @State private var email = ""
    @State private var submitting = false
    @State private var submitted = false
    @State private var error: String?

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedDesc: String { desc.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Form {
            Section {
                Text(language.t("feedback.title")).font(.title2.bold())
                Text(language.t("feedback.subtitle")).font(.subheadline).foregroundStyle(.secondary)
            }
            Section {
                Picker(language.t("feedback.typeLabel"), selection: $type) {
                    Text(language.t("feedback.typeIssue")).tag("issue")
                    Text(language.t("feedback.typeConcern")).tag("concern")
                    Text(language.t("feedback.typeSuggestion")).tag("suggestion")
                    Text(language.t("feedback.typeResort")).tag("resort_suggestion")
                }
                TextField(language.t("feedback.titlePlaceholder"), text: $title)
                TextField(language.t("feedback.descPlaceholder"), text: $desc, axis: .vertical).lineLimit(4...8)
                TextField(language.t("feedback.emailLabel"), text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
            }
            if let err = error {
                Section { Text(err).foregroundStyle(.red) }
            }
            if submitted {
                Section { Label(language.t("feedback.success"), systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
            }
            Section {
                Button {
                    Task { await submit() }
                } label: {
                    HStack { if submitting { ProgressView().padding(.trailing, 4) }; Text(submitting ? language.t("feedback.submitting") : language.t("feedback.submit")) }
                }
                .disabled(submitting || trimmedTitle.isEmpty || trimmedDesc.isEmpty)
            }
            Section {
                Text(language.t("feedback.thankYou")).font(.subheadline.bold())
                Text(language.t("feedback.thankYouDesc")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(language.t("nav.feedback"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
    }

    private func submit() async {
        submitting = true; error = nil
        defer { submitting = false }
        // Email is optional, but when provided it must be well-formed —
        // a bad address previously submitted successfully.
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanEmail.isEmpty, !isValidEmail(cleanEmail) {
            error = language.t("auth.invalidEmail")
            return
        }
        do {
            _ = try await API.Feedback.create(.init(feedback_type: type, title: trimmedTitle, description: trimmedDesc, email: cleanEmail))
            submitted = true
            title = ""; desc = ""; email = ""
        } catch let e as APIError {
            error = e.errorDescription
        } catch let e {
            error = e.localizedDescription
        }
    }
}
