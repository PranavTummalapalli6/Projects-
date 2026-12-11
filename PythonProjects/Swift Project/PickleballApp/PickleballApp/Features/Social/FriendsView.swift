import CoreImage.CIFilterBuiltins
import PickleCore
import SwiftUI
import VisionKit

struct FriendsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showQR = false
    @State private var showScanner = false
    @State private var showCodeEntry = false
    @State private var typedCode = ""
    @State private var message: String?
    @State private var invite: GameInvite?
    @State private var confirmBlock: Friend?
    @State private var chat: ChatTarget?
    @State private var showName = false

    struct ChatTarget: Identifiable, Hashable { let id: UUID; let name: String }

    var body: some View {
        NavigationStack {
            Group {
                if !env.account.hasAccount {
                    ScrollView { SignInGateView(title: "Sign in to add friends", message: "Add friends with a QR code or when you're next to each other, challenge them, and see how much everyone's playing.").frame(maxWidth: .infinity) }
                } else {
                    list
                }
            }
            .background(Theme.groupedBackground)
            .navigationTitle("Friends")
            .task { await env.account.refresh(); if env.account.hasAccount { await env.games.refresh() } }
            .onChange(of: env.account.hasAccount) { _, has in if has { Task { await env.games.refresh() } } }
            .onChange(of: env.account.needsName) { _, needs in showName = needs }
            .onAppear { showName = env.account.needsName }
            .sheet(isPresented: $showName) { DisplayNameSheet() }
            .navigationDestination(item: $chat) { t in ConversationView(friendID: t.id, friendName: t.name) }
            .sheet(isPresented: $showQR) { MyCodeSheet(code: env.account.profile?.friendCode ?? "") }
            .sheet(isPresented: $showScanner) {
                CodeScannerSheet { code in Task { await send(code: code) } }
            }
            .sheet(item: $invite) { i in StartGameSheet(facility: env.visits.currentFacility, invite: i) }
            .alert("Enter a friend code", isPresented: $showCodeEntry) {
                TextField("8-character code", text: $typedCode).textInputAutocapitalization(.characters)
                Button("Add") { let c = typedCode; typedCode = ""; Task { await send(code: c) } }
                Button("Cancel", role: .cancel) { typedCode = "" }
            }
            .confirmationDialog("Block \(confirmBlock?.displayName ?? "")?", isPresented: Binding(get: { confirmBlock != nil }, set: { if !$0 { confirmBlock = nil } }), titleVisibility: .visible) {
                Button("Block", role: .destructive) {
                    if let f = confirmBlock { Task { try? await env.social.block(f.userId); env.log("user_blocked"); await env.games.refresh() } }
                }
            } message: { Text("They won't be able to find you, add you, or see your posts, and you won't see theirs.") }
        }
    }

    private var list: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your friend code").font(.caption).foregroundStyle(.secondary)
                        Text(env.account.profile?.friendCode ?? "—").font(.title2.weight(.bold).monospaced())
                            .accessibilityIdentifier("myFriendCode")
                    }
                    Spacer()
                    Button { showQR = true } label: { Image(systemName: "qrcode").font(.title).frame(width: 52, height: 52) }
                        .accessibilityLabel("Show my QR code")
                }
                NavigationLink { NearbyAddView() } label: { Label("Players nearby", systemImage: "dot.radiowaves.left.and.right") }
                    .accessibilityIdentifier("playersNearby")
                Button { showScanner = true } label: { Label("Scan a friend's code", systemImage: "qrcode.viewfinder") }
                Button { showCodeEntry = true } label: { Label("Enter a code", systemImage: "keyboard") }
                if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
            } header: { Text("Add friends") }

            let lists = env.games.friendsList
            if !env.games.conversations.isEmpty {
                Section("Messages") {
                    ForEach(env.games.conversations) { c in
                        Button { chat = ChatTarget(id: c.friendId, name: c.displayName) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.crop.circle.fill").font(.title2).foregroundStyle(Theme.accent)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(c.displayName).font(.headline).foregroundStyle(.primary)
                                        Spacer()
                                        Text(c.lastAt, style: .relative).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Text((c.lastFromMe ? "You: " : "") + c.lastBody).font(.subheadline)
                                        .foregroundStyle(c.unread > 0 ? .primary : .secondary).lineLimit(1)
                                }
                                if c.unread > 0 {
                                    Text("\(c.unread)").font(.caption.bold()).foregroundStyle(.white)
                                        .frame(minWidth: 22, minHeight: 22).background(Theme.accent, in: Capsule())
                                        .accessibilityLabel("\(c.unread) unread")
                                }
                            }
                        }
                        .accessibilityIdentifier("conversation_\(c.displayName)")
                    }
                }
            }
            if !lists.incoming.isEmpty {
                Section("Requests") {
                    ForEach(lists.incoming) { r in
                        HStack {
                            Text(r.displayName)
                            Spacer()
                            Button("Accept") {
                                Task { try? await env.social.respondFriendRequest(r.requestId, accept: true); env.log("friend_added"); await env.games.refresh() }
                            }.buttonStyle(.borderedProminent)
                            Button("Decline") {
                                Task { try? await env.social.respondFriendRequest(r.requestId, accept: false); await env.games.refresh() }
                            }.buttonStyle(.bordered)
                        }
                    }
                }
            }
            Section {
                if lists.friends.isEmpty {
                    Text("No friends yet. Show your QR code at the courts, or use Players nearby.").foregroundStyle(.secondary)
                }
                ForEach(lists.friends) { f in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(f.displayName).font(.headline)
                            Text(friendLine(f)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { chat = ChatTarget(id: f.userId, name: f.displayName) } label: {
                            Image(systemName: "bubble.left.fill").font(.title3).frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Message \(f.displayName)")
                        .accessibilityIdentifier("message_\(f.displayName)")
                        Menu {
                            Button { invite = GameInvite(friend: f.candidate, role: .partner) } label: { Label("Team up", systemImage: "person.2.fill") }
                            Button { invite = GameInvite(friend: f.candidate, role: .opponent) } label: { Label("Challenge", systemImage: "flag.2.crossed.fill") }
                        } label: {
                            Label("Play", systemImage: "figure.pickleball").labelStyle(.iconOnly).font(.title3).frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel("Play with \(f.displayName)")
                        .accessibilityIdentifier("playWith_\(f.displayName)")
                    }
                    .swipeActions {
                        Button("Block", role: .destructive) { confirmBlock = f }
                        Button("Remove") { Task { try? await env.social.removeFriend(f.userId); await env.games.refresh() } }.tint(.gray)
                    }
                    .contextMenu {
                        Button { chat = ChatTarget(id: f.userId, name: f.displayName) } label: { Label("Message", systemImage: "bubble.left") }
                        Button { invite = GameInvite(friend: f.candidate, role: .partner) } label: { Label("Team up", systemImage: "person.2") }
                        Button { invite = GameInvite(friend: f.candidate, role: .opponent) } label: { Label("Challenge", systemImage: "flag.2.crossed") }
                        Button { Task { try? await env.social.removeFriend(f.userId); await env.games.refresh() } } label: { Label("Remove friend", systemImage: "person.badge.minus") }
                        Button(role: .destructive) { confirmBlock = f } label: { Label("Block", systemImage: "hand.raised") }
                    }
                }
            } header: { Text("Friends") } footer: {
                Text("You: \(Format.playTime(lists.myWeeklyMinutes ?? 0)) at courts this week. Friends who share their hours are shown above.")
            }
        }
        .refreshable { await env.games.refresh() }
    }

    private func friendLine(_ f: Friend) -> String {
        var parts: [String] = []
        if let r = f.rating { parts.append("≈" + RatingDisplay.band(forRating: r).displayName) }
        else if let b = f.skillBand, b != .unknown { parts.append(b.displayName) }
        if let m = f.weeklyMinutes { parts.append("\(Format.playTime(m)) this week") }
        if let g = f.gamesThisWeek, g > 0 { parts.append("\(g) game\(g == 1 ? "" : "s")") }
        return parts.joined(separator: " · ")
    }

    private func send(code: String) async {
        let cleaned = Self.parseCode(code)
        guard let cleaned else { message = "That doesn't look like a Dinksy code."; return }
        let r = try? await env.social.sendFriendRequest(code: cleaned, userID: nil)
        switch r?.status {
        case "sent": message = "Request sent."; env.log("friend_request_sent", props: ["method": .string("code")])
        case "accepted": message = "You're now friends!"; env.log("friend_added")
        case "already_friends": message = "You're already friends."
        case "pending": message = "Request already sent."
        case "self": message = "That's your own code."
        default: message = "No player found with that code."
        }
        await env.games.refresh()
    }

    /// Accepts "dinksy://friend/ABCD2345" or a bare 8-character code.
    static func parseCode(_ raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = (s.lowercased().hasPrefix("dinksy://friend/") ? String(s.dropFirst("dinksy://friend/".count)) : s).uppercased()
        return code.count == 8 && code.allSatisfy { $0.isLetter || $0.isNumber } ? code : nil
    }
}

struct MyCodeSheet: View {
    let code: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let image = Self.qr("dinksy://friend/\(code)") {
                    Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                        .frame(maxWidth: 260).padding().background(.white, in: RoundedRectangle(cornerRadius: Theme.Radius.m))
                        .accessibilityLabel("QR code for friend code \(code)")
                }
                Text(code).font(.largeTitle.weight(.bold).monospaced())
                Text("Have a friend scan this in Dinksy → Friends → Scan a friend's code.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                ShareLink(item: "Add me on Dinksy! My friend code is \(code)") { Label("Share code", systemImage: "square.and.arrow.up") }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding()
            .navigationTitle("My code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    static func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let out = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// Camera QR scanner (VisionKit); falls back to typing the code on devices without scanning support.
struct CodeScannerSheet: View {
    let onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""

    var body: some View {
        NavigationStack {
            Group {
                if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                    QRScanner { code in onCode(code); dismiss() }.ignoresSafeArea(edges: .bottom)
                } else {
                    Form {
                        Section { TextField("Friend code", text: $typed).textInputAutocapitalization(.characters) }
                            footer: { Text("Scanning isn't available on this device. Type the 8-character code instead.") }
                        Button("Add friend") { onCode(typed); dismiss() }.disabled(typed.count < 8)
                    }
                }
            }
            .navigationTitle("Scan code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

private struct QRScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced,
                                           recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        private var done = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for case .barcode(let code) in items {
                if let value = code.payloadStringValue, FriendsView.parseCode(value) != nil {
                    done = true
                    scanner.stopScanning()
                    onCode(value)
                    return
                }
            }
        }
    }
}

/// Friends-by-proximity: everyone with this screen (or Start game) open nearby shows up; tap to send a request.
struct NearbyAddView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var sent: Set<UUID> = []

    var body: some View {
        List {
            Section {
                if env.nearby.peers.isEmpty {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Looking for players nearby… Ask your friend to open Friends → Players nearby too.").foregroundStyle(.secondary)
                    }
                }
                ForEach(env.nearby.peers) { p in
                    HStack {
                        Label(p.name, systemImage: "person.crop.circle.fill")
                        Spacer()
                        if sent.contains(p.id) {
                            Text("Sent").foregroundStyle(.secondary)
                        } else {
                            Button("Add") {
                                Task {
                                    _ = try? await env.social.sendFriendRequest(code: nil, userID: p.id)
                                    sent.insert(p.id)
                                    env.log("friend_request_sent", props: ["method": .string("nearby")])
                                }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
            } footer: {
                Text("Uses Bluetooth and local Wi-Fi only while this screen is open. Only your name is shared.")
            }
        }
        .navigationTitle("Players nearby")
        .task {
            if let id = await env.account.myUserID, let name = env.account.profile?.displayName { env.nearby.start(myID: id, name: name) }
        }
        .onDisappear { env.nearby.stop() }
    }
}
