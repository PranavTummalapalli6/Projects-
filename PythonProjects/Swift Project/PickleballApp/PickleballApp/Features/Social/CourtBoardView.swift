import PickleCore
import SwiftUI

/// Per-court board ("Looking for players", court news). Reading is open to everyone; posting needs an account.
/// The server masks profanity, refuses slurs (with a 1-hour mute) and auto-hides posts reported twice;
/// players can report, block and filter to friends only.
struct CourtBoardView: View {
    let facility: Facility
    @Environment(AppEnvironment.self) private var env
    @State private var posts: [CourtPost] = []
    @State private var friendsOnly = false
    @State private var draft = ""
    @State private var sending = false
    @State private var notice: (text: String, isError: Bool)?
    @State private var showName = false
    @State private var confirmBlock: CourtPost?

    var body: some View {
        List {
            Picker("Show", selection: $friendsOnly) {
                Text("Everyone").tag(false)
                Text("Friends").tag(true)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .disabled(!env.account.hasAccount)
            if posts.isEmpty {
                Text(friendsOnly ? "No posts from friends here yet." : "No posts yet. Looking for players? Say so here.")
                    .foregroundStyle(.secondary)
            }
            ForEach(posts) { post in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(post.isMine ? "You" : post.displayName).font(.subheadline.weight(.semibold))
                        if post.isFriend { Image(systemName: "person.2.fill").font(.caption).foregroundStyle(Theme.accent).accessibilityLabel("Friend") }
                        Spacer()
                        Text(post.createdAt, style: .relative).font(.caption).foregroundStyle(.secondary)
                    }
                    Text(post.body).font(.body)
                }
                .padding(.vertical, 2)
                .contextMenu { menu(for: post) }
                .swipeActions { swipe(for: post) }
            }
        }
        .navigationTitle("Court board")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { composer }
        .task { await load() }
        .onChange(of: friendsOnly) { _, _ in Task { await load() } }
        .refreshable { await load() }
        .sheet(isPresented: $showName) { DisplayNameSheet() }
        .confirmationDialog("Block \(confirmBlock?.displayName ?? "")?", isPresented: Binding(get: { confirmBlock != nil }, set: { if !$0 { confirmBlock = nil } }), titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                if let p = confirmBlock, let uid = p.userId {
                    Task { try? await env.social.block(uid); env.log("user_blocked", facilityID: facility.id); await load() }
                }
            }
        } message: { Text("You won't see their posts anymore, and they can't add you.") }
    }

    @ViewBuilder private func menu(for post: CourtPost) -> some View {
        if post.isMine {
            Button(role: .destructive) { Task { try? await env.social.deletePost(post.id); await load() } } label: { Label("Delete", systemImage: "trash") }
        } else if env.account.hasAccount {
            Button { report(post) } label: { Label("Report", systemImage: "exclamationmark.bubble") }
            Button(role: .destructive) { confirmBlock = post } label: { Label("Block \(post.displayName)", systemImage: "hand.raised") }
        }
    }

    @ViewBuilder private func swipe(for post: CourtPost) -> some View {
        if post.isMine {
            Button("Delete", role: .destructive) { Task { try? await env.social.deletePost(post.id); await load() } }
        } else if env.account.hasAccount {
            Button("Report") { report(post) }.tint(.orange)
            Button("Block", role: .destructive) { confirmBlock = post }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let notice {
                Text(notice.text).font(.footnote).foregroundStyle(notice.isError ? Theme.unavailable : .secondary)
            }
            if env.account.hasAccount {
                if let until = env.account.profile?.mutedUntil, until > Date() {
                    Label("You can post again at \(Format.time(until)).", systemImage: "speaker.slash.fill")
                        .font(.footnote).foregroundStyle(Theme.unavailable)
                } else {
                    HStack(alignment: .bottom) {
                        TextField("Looking for players? Court news?", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .padding(10)
                            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.m))
                            .accessibilityIdentifier("postField")
                        Button { send() } label: { Image(systemName: "arrow.up.circle.fill").font(.system(size: 34)) }
                            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.count > 280 || sending)
                            .accessibilityLabel("Send")
                            .accessibilityIdentifier("sendPost")
                    }
                    Text("\(draft.count)/280 · Be kind: offensive language is blocked.").font(.caption2).foregroundStyle(.secondary)
                }
            } else {
                SignInGateView(title: "Sign in to post", message: "Reading is open to everyone; posting needs an account.")
            }
        }
        .padding()
        .background(.regularMaterial)
    }

    private func load() async {
        posts = (try? await env.social.listPosts(facilityID: facility.id, friendsOnly: friendsOnly)) ?? posts
    }

    private func report(_ post: CourtPost) {
        Task {
            try? await env.social.reportPost(post.id, reason: nil)
            env.log("post_reported", facilityID: facility.id)
            notice = ("Thanks — reported. You won't see that post again.", false)
            await load()
        }
    }

    private func send() {
        if env.account.needsName { showName = true; return }
        sending = true
        let body = draft
        Task {
            defer { sending = false }
            guard let r = try? await env.social.postMessage(facilityID: facility.id, body: body) else {
                notice = ("Couldn't post right now.", true); return
            }
            switch r.status {
            case "posted":
                draft = ""; notice = nil; env.log("post_sent", facilityID: facility.id)
            case "masked":
                draft = ""; notice = ("Posted. Some words were replaced with ****.", false); env.log("post_masked", facilityID: facility.id)
            case "blocked":
                notice = ("Not posted — it contains language that isn't allowed. You can post again at \(r.mutedUntil.map(Format.time) ?? "later").", true)
                env.log("post_blocked", facilityID: facility.id)
                await env.account.refresh()
            case "muted":
                notice = ("You can post again at \(r.mutedUntil.map(Format.time) ?? "later").", true)
            case "name_required":
                showName = true
            case "rate_limited":
                notice = ("Slow down a little — try again in a minute.", true)
            default:
                notice = ("Couldn't post that.", true)
            }
            await load()
        }
    }
}
