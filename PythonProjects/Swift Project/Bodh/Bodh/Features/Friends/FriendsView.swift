import SwiftUI
import BodhKit
import AuthenticationServices

struct FriendsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var social: SocialService
    @State private var addingByCode = false
    @State private var watching: FeedItem?
    @State private var reporting: FeedItem?
    @State private var inviteURL: URL?
    @State private var pickingContact = false
    @State private var messageRecipient: String?
    @State private var inviteNotice: String?

    var body: some View {
        NavigationStack {
            Group {
                if !social.isAvailable {
                    ContentUnavailableView("Friends are coming", systemImage: "person.2",
                                           description: Text("This build isn't connected to Bodh's server yet. Your daily verse, collection and widgets work fully offline."))
                } else if social.profile == nil {
                    signInPrompt
                } else {
                    list
                }
            }
            .navigationTitle("Friends")
            .toolbar {
                if social.profile != nil {
                    Button { addingByCode = true } label: { Label("Add friend", systemImage: "person.badge.plus") }
                        .accessibilityIdentifier("friends.add")
                }
            }
            .sheet(isPresented: $addingByCode) { AddFriendSheet() }
            .sheet(item: $reporting) { ReportSheet(item: $0) }
            .sheet(isPresented: $pickingContact) {
                ContactPicker { phone in
                    pickingContact = false
                    messageRecipient = phone
                }
                .ignoresSafeArea()
            }
            .sheet(item: Binding(get: { messageRecipient.map(IdentifiedString.init) }, set: { messageRecipient = $0?.value })) { r in
                if let inviteURL, MessageComposer.canSend {
                    MessageComposer(recipient: r.value, body: inviteMessage(inviteURL)) { messageRecipient = nil }.ignoresSafeArea()
                } else if let inviteURL {
                    ShareLink(item: inviteURL, message: Text(inviteMessage(inviteURL))) { Label("Share invite", systemImage: "square.and.arrow.up") }
                        .presentationDetents([.height(160)])
                }
            }
            .fullScreenCover(item: $watching) { item in
                if let q = item.quoteID.flatMap(model.library.quote(id:)), let r = item.reveal {
                    RevealStage(kind: r, quote: q, mode: .friend(item.displayName), onFinished: { watching = nil })
                        .environmentObject(model)
                        .overlay(alignment: .topTrailing) {
                            Button { watching = nil } label: { Image(systemName: "xmark.circle.fill").font(.title) }
                                .tint(BodhColor.ivory).padding().accessibilityLabel("Close")
                                .accessibilityIdentifier("friendReveal.close")
                        }
                }
            }
            .alert("Bodh", isPresented: Binding(get: { social.lastError != nil || inviteNotice != nil },
                                                 set: { if !$0 { social.lastError = nil; inviteNotice = nil } })) {
                Button("OK") {}
            } message: { Text(social.lastError ?? inviteNotice ?? "") }
            .task(id: model.pendingInviteToken) { await acceptPendingInvite() }
            .refreshable { await social.refresh() }
        }
    }

    private var signInPrompt: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "person.2.circle").font(.system(size: 60)).foregroundStyle(BodhColor.forest).accessibilityHidden(true)
            Text("Wisdom with friends").font(.title2.weight(.semibold))
            Text("See the verses your friends choose to share, watch their reveals and send a 🙏. Your own verse stays private unless you turn sharing on.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.horizontal, 30)
            SignInWithAppleButton(.signIn) { social.prepareAppleRequest($0) } onCompletion: { result in
                Task { do { try await social.completeAppleSignIn(result) } catch { social.lastError = (error as? CancellationError) == nil ? error.localizedDescription : nil } }
            }
            .frame(height: 50).padding(.horizontal, 40)
            .accessibilityIdentifier("friends.apple")
            #if DEBUG
            if model.config.isUITesting {
                Button("Sign in (test)") { Task { await social.signInForTesting() } }.accessibilityIdentifier("friends.testSignIn")
            }
            #endif
            Spacer()
        }
    }

    private var list: some View {
        List {
            Section {
                myCode
            }
            if !social.requests.isEmpty {
                Section("Requests") {
                    ForEach(social.requests) { r in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(r.otherName).font(.body.weight(.medium))
                                Text(r.incoming ? "Wants to be friends" : "Request sent").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if r.incoming {
                                Button("Accept") { Task { await social.respond(r, accept: true) } }
                                    .buttonStyle(.borderedProminent).tint(BodhColor.forest)
                                    .accessibilityIdentifier("request.accept.\(r.otherName)")
                                Button("Decline") { Task { await social.respond(r, accept: false) } }.buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
            Section("Today") {
                if social.feed.isEmpty {
                    Text("No friends yet. Share your code or an invite link to begin.").foregroundStyle(.secondary)
                }
                ForEach(social.feed) { item in
                    FriendRow(item: item, quote: item.quoteID.flatMap(model.library.quote(id:)),
                              onWatch: { watching = item },
                              onReact: { emoji in Task { await social.react(item, emoji: emoji) } })
                    .contextMenu {
                        Button("Remove friend", systemImage: "person.badge.minus") { Task { await social.remove(item) } }
                        Button("Block", systemImage: "hand.raised", role: .destructive) { Task { await social.block(item.friendID) } }
                        Button("Report", systemImage: "exclamationmark.bubble") { reporting = item }
                    }
                    .swipeActions {
                        Button("Report") { reporting = item }.tint(.orange)
                        Button("Block", role: .destructive) { Task { await social.block(item.friendID) } }
                    }
                }
            }
        }
    }

    private var myCode: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your friend code").font(.caption).foregroundStyle(.secondary)
            HStack {
                Text(social.profile?.friendCode ?? "").font(.system(.title2, design: .monospaced).weight(.semibold))
                    .textSelection(.enabled).accessibilityIdentifier("friends.myCode")
                Spacer()
                Button { UIPasteboard.general.string = social.profile?.friendCode } label: { Image(systemName: "doc.on.doc") }
                    .accessibilityLabel("Copy friend code")
            }
            HStack {
                Button {
                    Task { inviteURL = await social.inviteURL(host: model.config.inviteHost) }
                } label: { Label("Invite link", systemImage: "link") }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("friends.inviteLink")
                Button {
                    Task {
                        if inviteURL == nil { inviteURL = await social.inviteURL(host: model.config.inviteHost) }
                        if inviteURL != nil { pickingContact = true }
                    }
                } label: { Label("From contacts", systemImage: "person.crop.circle.badge.plus") }
                .buttonStyle(.bordered)
            }
            if let inviteURL {
                ShareLink(item: inviteURL, message: Text(inviteMessage(inviteURL))) {
                    Label("Share invite", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("friends.shareInvite")
                Text("Invite links work once and expire after 7 days.").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func inviteMessage(_ url: URL) -> String {
        "Join me on Bodh for a daily verse from the Gita and the Ramayana: \(url.absoluteString)"
    }

    private func acceptPendingInvite() async {
        guard let token = model.pendingInviteToken else { return }
        guard social.profile != nil else {
            if social.isAvailable { inviteNotice = "Sign in to accept your friend's invite." }
            return
        }
        model.pendingInviteToken = nil
        if let name = await social.acceptInvite(token: token) { inviteNotice = "You're now friends with \(name)." }
    }
}

private struct IdentifiedString: Identifiable { let value: String; var id: String { value } }

/// A friend's day: their verse (if shared) with the emblem of the reveal they got, which can be watched.
struct FriendRow: View {
    let item: FeedItem
    let quote: Quote?
    let onWatch: () -> Void
    let onReact: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(item.displayName).font(.headline)
                Spacer()
                if let key = item.dayKey, let day = LocalDay(key: key) {
                    Text(day.formatted(.dateTime.month(.abbreviated).day())).font(.caption).foregroundStyle(.secondary)
                }
            }
            if let quote, let reveal = item.reveal {
                HStack(alignment: .top, spacing: 12) {
                    Button(action: onWatch) {
                        VStack(spacing: 4) {
                            RevealEmblem(reveal, size: 46)
                            Image(systemName: "play.circle.fill").font(.caption).foregroundStyle(BodhColor.forest)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Watch \(item.displayName)'s reveal: \(reveal.title)")
                    .accessibilityIdentifier("friend.watch.\(item.displayName)")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("“\(quote.shortText)”").font(.bodhQuote(.body)).fixedSize(horizontal: false, vertical: true)
                        Text(quote.compactCitation).font(.caption.weight(.semibold)).foregroundStyle(BodhColor.maroon)
                        Text(reveal.title).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            } else if item.revealedAt != nil {
                Label("Revealed today's verse", systemImage: "checkmark.seal").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text(item.dayKey == nil ? "Not shared" : "Hasn't revealed yet").font(.subheadline).foregroundStyle(.secondary)
            }
            if item.dayKey != nil && (quote != nil || item.revealedAt != nil) {
                HStack(spacing: 8) {
                    ForEach(allowedReactions, id: \.self) { e in
                        let count = item.reactions[e] ?? 0
                        Button { onReact(e) } label: {
                            Text(count > 0 ? "\(e) \(count)" : e)
                                .font(.callout).padding(.horizontal, 8).frame(minHeight: 32)
                                .background(Capsule().fill(item.myReaction == e ? BodhColor.gold.opacity(0.35) : Color.secondary.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("React \(e)\(count > 0 ? ", \(count)" : "")")
                        .accessibilityAddTraits(item.myReaction == e ? .isSelected : [])
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }
}

struct AddFriendSheet: View {
    @EnvironmentObject private var social: SocialService
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("BODH-XXXXXX", text: $code)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .font(.system(.title3, design: .monospaced))
                        .accessibilityIdentifier("addFriend.code")
                } header: { Text("Friend code") } footer: {
                    Text("Ask your friend for the code shown at the top of their Friends tab.")
                }
                Button {
                    busy = true
                    Task { if await social.sendRequest(code: code) { dismiss() }; busy = false }
                } label: { if busy { ProgressView() } else { Text("Send request") } }
                .disabled(code.count < 6 || busy)
                .accessibilityIdentifier("addFriend.send")
            }
            .navigationTitle("Add a friend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}

struct ReportSheet: View {
    let item: FeedItem
    @EnvironmentObject private var social: SocialService
    @Environment(\.dismiss) private var dismiss
    @State private var reason: ReportReason = .spam
    @State private var details = ""
    @State private var alsoBlock = true

    var body: some View {
        NavigationStack {
            Form {
                Picker("Reason", selection: $reason) { ForEach(ReportReason.allCases) { Text($0.label).tag($0) } }
                TextField("Details (optional)", text: $details, axis: .vertical).lineLimit(3...6)
                Toggle("Also block \(item.displayName)", isOn: $alsoBlock)
            }
            .navigationTitle("Report \(item.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        Task {
                            let ok = await social.report(item.friendID, reason: reason, details: details.isEmpty ? nil : String(details.prefix(500)))
                            if ok && alsoBlock { await social.block(item.friendID) }
                            if ok { dismiss() }
                        }
                    }
                }
            }
        }
    }
}

struct PrivacySettingsView: View {
    @EnvironmentObject private var social: SocialService

    var body: some View {
        Form {
            if let p = social.profile {
                Section {
                    Toggle("Share my daily verse", isOn: Binding(get: { p.shareDailyVerse },
                                                                 set: { v in Task { await social.updatePrivacy { $0.shareDailyVerse = v } } }))
                        .accessibilityIdentifier("privacy.shareVerse")
                } footer: { Text("Friends see today's verse and the emblem of your reveal, and can watch it. Off by default.") }
                Section {
                    Toggle("Show when I've revealed", isOn: Binding(get: { p.shareActivity },
                                                                    set: { v in Task { await social.updatePrivacy { $0.shareActivity = v } } }))
                } footer: { Text("Friends see a check mark once you've revealed, without the verse.") }
                Section {
                    Toggle("Accept friend requests", isOn: Binding(get: { p.acceptRequests },
                                                                   set: { v in Task { await social.updatePrivacy { $0.acceptRequests = v } } }))
                } footer: { Text("When off, nobody can add you with your code. Invite links you send still work.") }
                Section("Display name") {
                    DisplayNameField(initial: p.displayName) { name in Task { await social.updatePrivacy { $0.displayName = name } } }
                }
            }
        }
        .navigationTitle("Friends privacy")
    }
}

private struct DisplayNameField: View {
    let initial: String
    let onCommit: (String) -> Void
    @State private var text = ""
    var body: some View {
        TextField("Name", text: $text)
            .onAppear { text = initial }
            .onSubmit {
                let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if (1...40).contains(t.count) { onCommit(t) } else { text = initial }
            }
            .submitLabel(.done)
    }
}
