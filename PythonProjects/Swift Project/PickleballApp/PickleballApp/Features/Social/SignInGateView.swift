import AuthenticationServices
import SwiftUI

/// Shown wherever a real account is required (friends, games, posting). Browsing never needs one.
struct SignInGateView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.colorScheme) private var scheme
    var title = "Sign in to play with friends"
    var message = "Log games and scores, add friends, challenge them and post on court boards. Your reports so far come with you."

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2.circle.fill").font(.system(size: 52)).foregroundStyle(Theme.accent)
            Text(title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            if env.account.isDemo {
                Button("Continue as demo player") { Task { await env.account.demoSignIn() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("demoSignIn")
            } else {
                SignInWithAppleButton(.signIn) { env.account.prepare($0) } onCompletion: { result in
                    Task { await env.account.complete(result) }
                }
                .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
                .frame(height: 52)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.m, style: .continuous))
            }
            if let e = env.account.errorMessage { Text(e).font(.footnote).foregroundStyle(Theme.unavailable) }
        }
        .padding(24)
        .frame(maxWidth: 460)
    }
}

/// Asks for the name friends and court boards will show.
struct DisplayNameSheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var error: String?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("First name or nickname", text: $name)
                        .textInputAutocapitalization(.words)
                        .accessibilityIdentifier("displayNameField")
                } header: { Text("What should friends see?") } footer: {
                    Text(error ?? "Shown to friends, in games and on court boards. 2–30 characters.")
                        .foregroundStyle(error == nil ? Color.secondary : Theme.unavailable)
                }
                Button {
                    saving = true
                    Task {
                        error = await env.account.setDisplayName(name)
                        saving = false
                        if error == nil { dismiss() }
                    }
                } label: { if saving { ProgressView() } else { Text("Save") } }
                    .disabled(name.trimmingCharacters(in: .whitespaces).count < 2 || saving)
                    .accessibilityIdentifier("saveDisplayName")
            }
            .navigationTitle("Your name")
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
    }
}
