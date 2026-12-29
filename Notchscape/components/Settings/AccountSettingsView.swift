import SwiftUI

struct AccountSettingsView: View {
    @ObservedObject private var account = AccountManager.shared
    @State private var confirmRestore = false
    @State private var confirmUpload = false
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section {
                profile
                if let message = account.message {
                    Label(message, systemImage: "info.circle")
                        .font(.callout)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if account.user == nil {
                Section {
                    AccountSignInControls(useSettingsRows: true)
                } header: {
                    Text("Sign In")
                } footer: {
                    Text("Sign-in and sync are in preview. Sign-in opens in your browser, and an account is optional.")
                }
            }
            if account.user != nil {
                Section("Sign-in & Recovery") {
                    switch account.signInProvider {
                    case .google:
                        Label("Google", systemImage: "person.crop.circle.badge.checkmark")
                        Text("Manage your sign-in and password recovery through your Google Account.")
                            .font(.callout).foregroundStyle(.secondary)
                    case .email:
                        Label("Email and Password", systemImage: "envelope")
                        Text("Use Forgot Password on the browser sign-in page if you need to reset your password.")
                            .font(.callout).foregroundStyle(.secondary)
                    case .microsoftWork:
                        Label("Microsoft Work Account", systemImage: "building.2")
                        Text("Your organization manages sign-in and account recovery.")
                            .font(.callout).foregroundStyle(.secondary)
                    case .apple, .other:
                        Label("Existing account", systemImage: "person.crop.circle.badge.checkmark")
                        Text("This Mac is still signed in to an existing account.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
                Section {
                    Toggle("Automatically save changes on this Mac", isOn: Binding(
                        get: { account.automaticSync }, set: { account.setAutomaticSync($0) }))
                        .disabled(!account.hasSyncBaseline)
                    if let detail = account.cloudCopyDetail {
                        LabeledContent("Cloud Copy", value: detail)
                    }
                    Button("Check for Changes") { Task { await account.syncIfSafe() } }
                        .disabled(!account.automaticSync)
                } header: { Text("Settings Sync") }
                footer: {
                    Text(account.syncAvailable
                         ? "Choose which copy to keep before turning on sync. If both Macs change, you’ll be asked which copy to keep. Automatic sync pauses after sign-out or restart."
                         : "Cloud sync is still being configured. Your settings stay on this Mac.")
                }
                .disabled(account.busy || !account.syncAvailable)
                Section {
                    Button("Check Saved Cloud Profile") { Task { await account.checkCloudCopy() } }
                    Button("Save This Mac’s Settings…") { confirmUpload = true }
                    Button("Restore Cloud Settings…") { confirmRestore = true }
                } header: { Text("Manage Cloud Copy") }
                .disabled(account.busy || !account.syncAvailable)
                Section {
                    Button("Delete Cloud Settings…", role: .destructive) { confirmDelete = true }
                        .disabled(account.busy || !account.syncAvailable)
                } header: { Text("Saved Cloud Data") }
                footer: { Text("Deletes the cloud copy of your preferences. Your account and the settings on this Mac are kept.") }
            }
            Section("What stays on your Mac") {
                Label("HUD permissions and display setup", systemImage: "macwindow")
                Label("AI conversations, calendar events and files", systemImage: "lock.shield")
                Label("Location, shortcuts and credentials", systemImage: "hand.raised")
                Text("Device connections stay on this Mac. Keychain stores your sign-in session. Notchscape never saves your account password.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if account.user != nil {
                Section {
                    Button("Sign Out on This Mac") { account.signOut() }
                        .disabled(account.busy)
                }
            }
        }
        .navigationTitle("Account")
        .task { await account.syncIfSafe() }
        .confirmationDialog("Replace your cloud copy with this Mac’s settings?", isPresented: $confirmUpload) {
            Button("Save This Mac’s Settings") { Task { await account.saveThisMac() } }
        } message: { Text("Other Macs can restore supported settings, including layouts, themes, media controls, alerts and desktop effects.") }
        .confirmationDialog("Restore your saved settings on this Mac?", isPresented: $confirmRestore) {
            Button("Restore Cloud Settings") { Task { await account.restoreCloud() } }
        } message: { Text("This replaces the supported choices on this Mac. HUD permissions and private data stay unchanged.") }
        .confirmationDialog("Delete your saved cloud settings?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Cloud Settings", role: .destructive) { Task { await account.deleteCloudSettings() } }
        } message: { Text("This cannot be undone. Your account and this Mac’s local settings will remain.") }
    }

    private var profile: some View {
        let name = account.sidebarDisplayName
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                AccountAvatar(name: name, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name ?? "Notchscape Account")
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    if let user = account.user {
                        Text(user.email ?? "Email not shared")
                            .textSelection(.enabled)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Bring your layouts, themes and settings to another Mac.")
                            .foregroundStyle(.secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if let user = account.user {
                Label(user.emailVerified == true ? "Email verified" : "Verify your email before syncing",
                      systemImage: user.emailVerified == true ? "checkmark.seal" : "envelope.badge")
                    .foregroundStyle(user.emailVerified == true ? Color.secondary : Color.primary)
                HStack(spacing: 8) {
                    Button("Refresh Account Status") { Task { await account.refreshAccountStatus() } }
                        .disabled(account.busy)
                    if account.busy {
                        ProgressView().controlSize(.small).accessibilityLabel("Updating account")
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AccountAvatar: View {
    let name: String?
    let size: CGFloat
    var accent = Color.accentColor

    var body: some View {
        let initials = name.flatMap { PersonNameComponentsFormatter().personNameComponents(from: $0) }
            .map { PersonNameComponentsFormatter.localizedString(from: $0, style: .abbreviated) } ?? ""
        Group {
            if initials.isEmpty {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.44, weight: .medium))
            } else {
                Text(initials)
                    .font(.system(size: size * 0.39, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, size * 0.12)
            }
        }
        .foregroundStyle(Color(nsColor: .contrastingForeground(on: NSColor(accent))))
        .frame(width: size, height: size)
        .background(accent, in: Circle())
        .accessibilityHidden(true)
    }

}

private struct AccountPreviewNotice: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Account Preview", systemImage: "flask")
                .font(.headline)
            Text("Sign-in and settings sync are still being tested. You can keep using the app without an account.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct AccountSignInControls: View {
    @ObservedObject private var account = AccountManager.shared
    var useSettingsRows = false

    var body: some View {
        if account.user == nil, useSettingsRows {
            Group {
                if account.googleSignInAvailable {
                    signInRow("Continue with Google", symbol: "person.crop.circle", method: .google)
                }
                if account.microsoftWorkSignInAvailable {
                    signInRow("Continue with Microsoft for Work", symbol: "building.2", method: .microsoftWork)
                }
                signInRow("Sign In with Email", symbol: "envelope", method: .email)
                signInRow("Create an Account", symbol: "person.badge.plus", method: .signUp)
            }
            .disabled(account.busy || !account.signInAvailable)
        } else if account.user == nil {
            VStack(alignment: .leading, spacing: 12) {
                if account.googleSignInAvailable {
                    Button("Continue with Google") { Task { await account.signIn(with: .google) } }
                        .buttonStyle(.borderedProminent)
                }
                if account.microsoftWorkSignInAvailable {
                    Button("Continue with Microsoft for Work") { Task { await account.signIn(with: .microsoftWork) } }
                        .buttonStyle(.bordered)
                }
                Button("Sign In with Email") { Task { await account.signIn(with: .email) } }
                    .buttonStyle(.bordered)
                Button("Create an Account") { Task { await account.signIn(with: .signUp) } }
                    .buttonStyle(.bordered)
                Text("Sign-in opens in your browser. New email accounts use a password.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .disabled(account.busy || !account.signInAvailable)
        } else {
            Label("Signed in", systemImage: "person.crop.circle.badge.checkmark")
        }
        if account.signingIn {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small).accessibilityHidden(true)
                Text("Finish sign-in in your browser").font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button("Cancel Sign-In") { account.cancelSignIn() }.buttonStyle(.bordered)
            }
        } else if account.busy {
            ProgressView().controlSize(.small).accessibilityLabel("Updating account")
        }
    }

    private func signInRow(_ title: LocalizedStringKey, symbol: String, method: AccountSignInFlow) -> some View {
        Button {
            Task { await account.signIn(with: method) }
        } label: {
            SettingsActionLabel(title: Text(title), symbol: symbol, trailingSymbol: "arrow.up.right")
        }
        .buttonStyle(SettingsSubpageButtonStyle())
        .accessibilityHint("Opens your browser")
    }

}

struct AccountOnboardingView: View {
    @ObservedObject private var account = AccountManager.shared
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "person.crop.circle")
                            .font(.system(size: 38)).foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text("Save your settings").font(.largeTitle.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text("Sign in to bring your layouts, themes and other supported settings to another Mac.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    AccountPreviewNotice()
                    AccountSignInControls()
                    if let message = account.message {
                        Text(message).font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button("Continue Without an Account") {
                account.continueWithoutAccount()
                onContinue()
            }
            .buttonStyle(.borderedProminent)
            if account.user != nil {
                Button("Continue with This Account", action: onContinue)
                    .disabled(account.busy)
            }
            Text("Camera, calendar, AI activity and HUD access stay on your Mac.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(30)
    }
}
