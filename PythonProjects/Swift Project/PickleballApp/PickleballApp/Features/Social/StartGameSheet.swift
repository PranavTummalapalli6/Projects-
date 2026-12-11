import PickleCore
import SwiftUI

/// A friend invited from the Friends tab, as a partner ("Team up") or an opponent ("Challenge").
struct GameInvite: Identifiable, Hashable {
    var friend: PlayerCandidate
    var role: FriendRole
    var id: UUID { friend.userID }
}

/// Start a game: choose singles/doubles; the other players are filled in automatically (an invited friend on
/// your team or the other team, then people nearby, friends, recent check-ins, then guests). Tap anyone to swap.
struct StartGameSheet: View {
    let facility: Facility?
    let invite: GameInvite?

    init(facility: Facility?, invite: GameInvite? = nil) {
        self.facility = facility
        self.invite = invite
        _role = State(initialValue: invite?.role ?? .opponent)
    }

    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var format: GameFormat = .doubles
    @State private var slots: [PlayerSlot] = []
    @State private var candidates: [PlayerCandidate] = []
    @State private var swapping: Int?
    @State private var manuallyEdited = false
    @State private var starting = false
    @State private var error: String?
    @State private var role: FriendRole

    private var friend: PlayerCandidate? { invite?.friend }
    private var effectiveRole: FriendRole { role.effective(for: format) }
    private var isChallenge: Bool { friend != nil && effectiveRole == .opponent }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label(facility?.name ?? "No court nearby — the game is logged without a court", systemImage: "mappin.and.ellipse")
                        .font(.subheadline)
                    Picker("Game", selection: $format) {
                        ForEach(GameFormat.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("formatPicker")
                    if let friend {
                        if format == .doubles {
                            Picker("\(friend.displayName) plays", selection: $role) {
                                Text("On my team").tag(FriendRole.partner)
                                Text("Against me").tag(FriendRole.opponent)
                            }
                            .accessibilityIdentifier("friendRolePicker")
                        } else {
                            Text("In singles, \(friend.displayName) is your opponent.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    ForEach(slots.indices, id: \.self) { i in
                        if i == 0 || i == format.playerCount / 2 {
                            Text(i == 0 ? "Your team" : "Opponents").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        Button { if slots[i] != .me { swapping = i } } label: { slotRow(slots[i]) }
                            .disabled(slots[i] == .me)
                            .accessibilityIdentifier("slot_\(i)")
                    }
                } header: { Text("Players") } footer: {
                    Text(footerText)
                }
                if let error { Text(error).foregroundStyle(Theme.unavailable) }
                Section {
                    Button {
                        start()
                    } label: { if starting { ProgressView() } else { Text(isChallenge ? "Start challenge" : "Start game") } }
                        .buttonStyle(PrimaryButtonStyle())
                        .listRowInsets(EdgeInsets())
                        .disabled(starting || slots.isEmpty)
                        .accessibilityIdentifier("confirmStartGame")
                }
            }
            .navigationTitle(friend.map { isChallenge ? "Challenge \($0.displayName)" : "Team up with \($0.displayName)" } ?? "New game")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task { await setUp() }
            .onDisappear { env.nearby.stop() }
            .onChange(of: format) { _, _ in manuallyEdited = false; replan() }
            .onChange(of: role) { _, _ in manuallyEdited = false; replan() }
            .onChange(of: env.nearby.peerIDs) { _, _ in Task { await reloadCandidates() } }
            .sheet(item: Binding(get: { swapping.map(SwapTarget.init) }, set: { swapping = $0?.index })) { target in
                SwapPlayerSheet(options: swapOptions(excluding: target.index), currentName: slots[target.index].label) { picked in
                    slots[target.index] = picked
                    manuallyEdited = true
                }
            }
        }
    }

    private struct SwapTarget: Identifiable { let index: Int; var id: Int { index } }

    private var footerText: String {
        let nearby = env.nearby.peers.count
        if candidates.isEmpty { return "Nobody detected yet. Guests are filled in — tap to swap, or ask friends to open Start game too." }
        var t = "\(candidates.count) player\(candidates.count == 1 ? "" : "s") found"
        if nearby > 0 { t += " (\(nearby) right next to you)" }
        if PlayerSlotPlanner.hasAlternatives(format: format, challenge: friend, candidates: candidates) { t += ". Not right? Tap a player to swap." }
        return t
    }

    private func slotRow(_ slot: PlayerSlot) -> some View {
        HStack {
            Image(systemName: slot == .me ? "person.fill" : (slot.userID == nil ? "person.crop.circle.dashed" : "person.crop.circle.fill"))
                .foregroundStyle(slot.userID == nil && slot != .me ? .secondary : Theme.accent)
            Text(slot.label).foregroundStyle(.primary)
            Spacer()
            if case .player(let c) = slot {
                if c.nearby { Pill(text: "Nearby", symbol: "dot.radiowaves.left.and.right", tint: Theme.available) }
                else if c.isFriend { Pill(text: "Friend", symbol: "person.2.fill", tint: Theme.accent) }
                else if let m = c.lastSeenMinutes { Text("here \(Int(m)) min ago").font(.caption).foregroundStyle(.secondary) }
            }
            if slot != .me { Image(systemName: "arrow.left.arrow.right").font(.caption).foregroundStyle(.tertiary) }
        }
        .frame(minHeight: 36)
    }

    private func setUp() async {
        if let id = await env.account.myUserID, let name = env.account.profile?.displayName {
            env.nearby.start(myID: id, name: name)
        }
        await env.games.refresh()
        await reloadCandidates()
        env.log("nearby_players_shown", facilityID: facility?.id, props: ["count": .int(candidates.count)])
    }

    private func reloadCandidates() async {
        candidates = await env.games.candidates(at: facility, nearbyIDs: env.nearby.peerIDs)
        // Nearby peers not known to the server yet (e.g. strangers who aren't checked in) still appear.
        for p in env.nearby.peers where !candidates.contains(where: { $0.userID == p.id }) {
            candidates.append(PlayerCandidate(userID: p.id, displayName: p.name, isFriend: false, nearby: true))
        }
        candidates = PlayerSlotPlanner.rank(candidates)
        if !manuallyEdited { replan() }
    }

    private func replan() {
        slots = PlayerSlotPlanner.plan(format: format, friend: friend, role: effectiveRole, candidates: candidates)
    }

    private func swapOptions(excluding index: Int) -> [PlayerCandidate] {
        let used = Set(slots.enumerated().filter { $0.offset != index }.compactMap { $0.element.userID })
        return candidates.filter { !used.contains($0.userID) }
    }

    private func start() {
        starting = true
        error = nil
        Task {
            do {
                try await env.games.start(at: facility, format: format, slots: slots, isChallenge: isChallenge,
                                          withFriend: friend != nil)
                Haptics.success()
                dismiss()
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription ?? "Couldn't start the game."
            }
            starting = false
        }
    }
}

struct SwapPlayerSheet: View {
    let options: [PlayerCandidate]
    let currentName: String
    let onPick: (PlayerSlot) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var guestName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("People here") {
                    if options.isEmpty { Text("Nobody else detected.").foregroundStyle(.secondary) }
                    ForEach(options) { c in
                        Button {
                            onPick(.player(c)); dismiss()
                        } label: {
                            HStack {
                                Text(c.displayName).foregroundStyle(.primary)
                                Spacer()
                                Text(c.nearby ? "Nearby" : c.isFriend ? "Friend" : c.lastSeenMinutes.map { "here \(Int($0)) min ago" } ?? "")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Or a guest") {
                    HStack {
                        TextField("Guest name (optional)", text: $guestName)
                        Button("Use") {
                            let name = guestName.trimmingCharacters(in: .whitespaces)
                            onPick(.guest(name.isEmpty ? "Guest" : String(name.prefix(30)))); dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Replace \(currentName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
