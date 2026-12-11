import PickleCore
import SwiftUI

/// One-on-one chat with a friend. Same rules as court boards: profanity masked, slurs refused with a 1-hour
/// mute, report hides a message, block ends the chat. Refreshes every few seconds while open.
struct ConversationView: View {
    let friendID: UUID
    let friendName: String
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var messages: [DirectMessage] = []
    @State private var draft = ""
    @State private var sending = false
    @State private var notice: (text: String, isError: Bool)?
    @State private var showName = false
    @State private var confirmBlock = false
    @State private var loaded = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    if loaded && messages.isEmpty {
                        Text("Say hi to \(friendName) — plan your next game.").font(.subheadline).foregroundStyle(.secondary)
                            .padding(.top, 40)
                    }
                    ForEach(messages) { m in
                        bubble(m).id(m.id)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .defaultScrollAnchor(.bottom)
            .onChange(of: messages.last?.id) { _, id in
                if let id { withAnimation { proxy.scrollTo(id, anchor: .bottom) } }
            }
        }
        .background(Theme.groupedBackground)
        .safeAreaInset(edge: .bottom) { composer }
        .navigationTitle(friendName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(role: .destructive) { confirmBlock = true } label: { Label("Block \(friendName)", systemImage: "hand.raised") }
                } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("More")
            }
        }
        .task {
            // Poll while the chat is open (cheap RPC; no push service needed for a first release).
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .onDisappear { Task { await env.games.refresh() } }
        .sheet(isPresented: $showName) { DisplayNameSheet() }
        .confirmationDialog("Block \(friendName)?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                Task {
                    try? await env.social.block(friendID)
                    env.log("user_blocked")
                    await env.games.refresh()
                    dismiss()
                }
            }
        } message: { Text("They won't be able to message you or see your posts, and they'll be removed from your friends.") }
    }

    private func bubble(_ m: DirectMessage) -> some View {
        HStack {
            if m.isMine { Spacer(minLength: 48) }
            VStack(alignment: m.isMine ? .trailing : .leading, spacing: 2) {
                Text(m.body)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .foregroundStyle(m.isMine ? .white : .primary)
                    .background(m.isMine ? Theme.accent : Theme.cardBackground,
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Text(m.createdAt.formatted(date: .omitted, time: .shortened) + (m.isMine && m.read ? " · Read" : ""))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .contextMenu {
                if !m.isMine {
                    Button { report(m) } label: { Label("Report message", systemImage: "exclamationmark.bubble") }
                    Button(role: .destructive) { confirmBlock = true } label: { Label("Block \(friendName)", systemImage: "hand.raised") }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(m.isMine ? "You" : friendName): \(m.body)")
            if !m.isMine { Spacer(minLength: 48) }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let notice {
                Text(notice.text).font(.footnote).foregroundStyle(notice.isError ? Theme.unavailable : .secondary)
            }
            if let until = env.account.profile?.mutedUntil, until > Date() {
                Label("You can send messages again at \(Format.time(until)).", systemImage: "speaker.slash.fill")
                    .font(.footnote).foregroundStyle(Theme.unavailable)
            } else {
                HStack(alignment: .bottom) {
                    TextField("Message \(friendName)", text: $draft, axis: .vertical)
                        .lineLimit(1...5)
                        .padding(10)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.m))
                        .accessibilityIdentifier("dmField")
                    Button { send() } label: { Image(systemName: "arrow.up.circle.fill").font(.system(size: 34)) }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.count > 500 || sending)
                        .accessibilityLabel("Send")
                        .accessibilityIdentifier("sendDM")
                }
            }
        }
        .padding()
        .background(.regularMaterial)
    }

    private func load() async {
        if let list = try? await env.social.listDirectMessages(with: friendID) { messages = list }
        loaded = true
    }

    private func report(_ m: DirectMessage) {
        Task {
            try? await env.social.reportDirectMessage(m.id)
            env.log("dm_reported")
            notice = ("Reported — that message is hidden. You can also block \(friendName) from the ••• menu.", false)
            await load()
        }
    }

    private func send() {
        if env.account.needsName { showName = true; return }
        sending = true
        let body = draft
        Task {
            defer { sending = false }
            guard let r = try? await env.social.sendDirectMessage(to: friendID, body: body) else {
                notice = ("Couldn't send right now.", true); return
            }
            switch r.status {
            case "sent":
                draft = ""; notice = nil; env.log("dm_sent")
            case "masked":
                draft = ""; notice = ("Sent. Some words were replaced with ****.", false); env.log("dm_masked")
            case "blocked":
                notice = ("Not sent — it contains language that isn't allowed. You can send messages again at \(r.mutedUntil.map(Format.time) ?? "later").", true)
                env.log("dm_blocked")
                await env.account.refresh()
            case "muted":
                notice = ("You can send messages again at \(r.mutedUntil.map(Format.time) ?? "later").", true)
            case "name_required":
                showName = true
            case "rate_limited":
                notice = ("Slow down a little — try again in a minute.", true)
            case "not_friends":
                notice = ("You can only message friends.", true)
            default:
                notice = ("Couldn't send that.", true)
            }
            await load()
        }
    }
}
