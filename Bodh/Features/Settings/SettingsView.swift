import SwiftUI
import BodhKit

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var social: SocialService
    @State private var reminderTime = Date()
    @State private var remindersOn = false
    @State private var confirmDelete = false
    @State private var deleteError: String?

    private var s: SharedSettings { model.settings }

    var body: some View {
        NavigationStack {
            Form {
                Section("Daily verse") {
                    Picker("Scripture", selection: binding(\.scripturePreference)) {
                        ForEach(ScripturePreference.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .accessibilityIdentifier("settings.scripture")
                    Text("Changes apply from tomorrow; today's verse never changes.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Reminder") {
                    Toggle("Daily reminder", isOn: $remindersOn)
                        .accessibilityIdentifier("settings.reminder")
                        .onChange(of: remindersOn) { _, on in
                            Task {
                                s.remindersEnabled = on ? await model.notifications.requestPermission() : false
                                remindersOn = s.remindersEnabled
                                model.settingsChanged()
                            }
                        }
                    if remindersOn {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .onChange(of: reminderTime) { _, t in
                                let c = Calendar.current.dateComponents([.hour, .minute], from: t)
                                s.reminderMinutes = (c.hour ?? 8) * 60 + (c.minute ?? 0)
                                model.settingsChanged()
                            }
                        Picker("Notification shows", selection: binding(\.notificationContent)) {
                            ForEach(NotificationContentMode.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                    }
                }
                Section("Widget") {
                    Picker("Widget shows", selection: binding(\.widgetSpoilerMode)) {
                        ForEach(WidgetSpoilerMode.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                }
                Section {
                    Toggle("Haptics", isOn: binding(\.hapticsEnabled))
                    Toggle("Sound", isOn: binding(\.soundEnabled))
                    Toggle("Tilt and motion", isOn: binding(\.motionEnabled))
                    Toggle("Calmer animations", isOn: binding(\.reducedIntensity))
                } header: { Text("Reveal") } footer: {
                    Text("With Reduce Motion on in iOS Settings, reveals use gentle fades, and every reveal can be completed with the Reveal wisdom button.")
                }
                accountSection
                Section("About") {
                    NavigationLink("Sources and translations") { SourcesView() }
                    NavigationLink("Privacy") { PrivacyInfoView() }
                    LabeledContent("Content version", value: model.library.contentVersion)
                    LabeledContent("Verses in library", value: "\(model.library.quotes.count)")
                    LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                remindersOn = s.remindersEnabled
                reminderTime = Calendar.current.date(bySettingHour: s.reminderMinutes / 60, minute: s.reminderMinutes % 60, second: 0, of: Date()) ?? Date()
            }
            .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete account and data", role: .destructive) {
                    Task {
                        do { try await social.deleteAccount() } catch { deleteError = error.localizedDescription }
                    }
                }
            } message: {
                Text("This permanently removes your profile, friends, reactions and synced history from Bodh's server. Your verses on this device stay. This cannot be undone.")
            }
            .alert("Couldn't delete account", isPresented: .constant(deleteError != nil)) {
                Button("OK") { deleteError = nil }
            } message: { Text(deleteError ?? "") }
        }
    }

    @ViewBuilder private var accountSection: some View {
        Section {
            if let profile = social.profile {
                LabeledContent("Signed in as", value: profile.displayName)
                NavigationLink("Friends privacy") { PrivacySettingsView() }
                Button("Sign out") { social.signOut() }
                Button("Delete account", role: .destructive) { confirmDelete = true }
                    .accessibilityIdentifier("settings.deleteAccount")
            } else if social.isAvailable {
                Text("You're using Bodh as a guest. Sign in from the Friends tab to sync and connect with friends.")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("Friends and sync are not set up in this build.").font(.footnote).foregroundStyle(.secondary)
            }
        } header: { Text("Account") }
    }

    private func binding<T>(_ kp: ReferenceWritableKeyPath<SharedSettings, T>) -> Binding<T> {
        Binding(get: { _ = model.settingsRevision; return s[keyPath: kp] },
                set: { s[keyPath: kp] = $0; model.settingsChanged() })
    }
}

struct SourcesView: View {
    var body: some View {
        List {
            Section("Bhagavad Gita") {
                Text("Translated by Kashinath Trimbak Telang, The Bhagavadgita (Sacred Books of the East, vol. 8, Clarendon Press, Oxford, 1882). Public domain. Text read from the scan of the 1882 edition on the Internet Archive. Sanskrit transcribed by Wikisource contributors.")
                Text("Telang prints no verse numbers, so Bodh cites the standard chapter and verse. Names are spelled plainly (Arjuna, Pritha) where Telang uses diacritics.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("Valmiki Ramayana") {
                Text("Translated into English prose by Manmatha Nath Dutt, The Ramayana (Calcutta, 1891–1894). Public domain. Text from Project Gutenberg eBooks #57265, #57826, #60188 and #62496.")
                Text("Bodh cites the kanda and Dutt's own section number; his numbering can differ from the Baroda critical edition.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("Our promise") {
                Text("Every verse is copied word for word from these translations and checked automatically. Anything that is not the translator's own words is clearly labelled.")
            }
            Section("Artwork") {
                Text("All reveal artwork is drawn in code for Bodh, inspired by Indian craft traditions. No third-party images are used.")
            }
        }
        .navigationTitle("Sources")
    }
}

struct PrivacyInfoView: View {
    var body: some View {
        List {
            Text("Your daily verse, collection and settings are stored on this device.")
            Text("If you sign in, Bodh stores your display name, friend code, favourites and reveal history so they sync. Friends only see today's verse if you turn that on.")
            Text("Contacts are only read when you choose a contact to invite. They are never uploaded.")
            Text("Bodh has no ads and no third-party tracking.")
        }
        .navigationTitle("Privacy")
    }
}
