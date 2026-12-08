import SwiftUI

/// Permanent account-deletion flow (Apple App Review requirement).
///
/// Reached from More ▸ Account ▸ Delete Account. Shows an explicit warning,
/// requires the user to type "DELETE", asks for a final confirmation, then calls
/// the backend deletion API and wipes the local session.
struct DeleteAccountView: View {
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var language: LanguageManager
    @Environment(\.dismiss) private var dismiss

    private enum Phase { case idle, deleting, success }

    @State private var confirmText = ""
    @State private var showConfirmAlert = false
    @State private var phase: Phase = .idle
    @State private var errorMessage: String?

    private let requiredWord = "DELETE"
    private var canDelete: Bool {
        confirmText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == requiredWord
    }

    var body: some View {
        ScrollView {
            Group {
                if phase == .success { successView } else { warningView }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(language.t("account.deleteTitle"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Warning / confirmation

    private var warningView: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title).foregroundStyle(.red)
                Text(language.t("account.deleteHeading")).font(.title2.bold())
            }

            Text(language.t("account.deleteWarning")).foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 10) {
                bullet(language.t("account.deletePoint1"))
                bullet(language.t("account.deletePoint2"))
                bullet(language.t("account.deletePoint3"))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 6) {
                Text(language.t("account.deleteTypePrompt")).font(.subheadline.bold())
                TextField(requiredWord, text: $confirmText)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled(true)
                    .disabled(phase == .deleting)
                    .padding(12)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            }

            if let err = errorMessage {
                Text(err).font(.subheadline).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button(role: .destructive) {
                showConfirmAlert = true
            } label: {
                HStack {
                    if phase == .deleting { ProgressView().tint(.white).padding(.trailing, 4) }
                    Text(language.t("account.deleteButton")).font(.headline)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(canDelete && phase != .deleting ? Color.red : Color.red.opacity(0.4),
                            in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .disabled(!canDelete || phase == .deleting)

            Text(language.t("account.deleteContactNote"))
                .font(.caption).foregroundStyle(.secondary)
        }
        .alert(language.t("account.deleteConfirmTitle"), isPresented: $showConfirmAlert) {
            Button(language.t("common.cancel"), role: .cancel) {}
            Button(language.t("account.deleteConfirmButton"), role: .destructive) {
                Task { await performDelete() }
            }
        } message: {
            Text(language.t("account.deleteConfirmMessage"))
        }
    }

    // MARK: - Success

    private var successView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56)).foregroundStyle(.green)
            Text(language.t("account.deleteSuccessTitle"))
                .font(.title2.bold()).multilineTextAlignment(.center)
            Text(language.t("account.deleteSuccessBody"))
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { dismiss() } label: {
                Text(language.t("common.done"))
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.red).font(.caption).padding(.top, 3)
            Text(text).font(.subheadline)
        }
    }

    private func performDelete() async {
        phase = .deleting
        errorMessage = nil
        do {
            try await auth.deleteAccount()
            phase = .success
        } catch let e as APIError {
            phase = .idle
            errorMessage = e.errorDescription ?? language.t("account.deleteError")
        } catch {
            phase = .idle
            errorMessage = language.t("account.deleteError")
        }
    }
}
