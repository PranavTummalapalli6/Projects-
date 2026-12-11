import PickleCore
import SwiftUI

/// "Play" tab: the game in progress, results to confirm, weekly time and game history.
struct PlayView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showStart = false
    @State private var showScore = false
    @State private var showName = false
    @State private var weatherShown: WeatherConditions?

    private var currentCourt: Facility? {
        env.visits.currentFacility ?? env.location.lastFix.flatMap { env.visits.facility(near: $0.point, within: 300) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !env.account.hasAccount {
                    ScrollView { SignInGateView().frame(maxWidth: .infinity) }
                } else {
                    List {
                        weeklySection
                        courtSection
                        activeSection
                        confirmSection
                        historySection
                    }
                    .refreshable { await env.games.refresh() }
                }
            }
            .background(Theme.groupedBackground)
            .navigationTitle("Play")
            .task {
                await env.account.refresh()
                if env.account.hasAccount { await env.games.refresh() }
            }
            .onChange(of: env.account.hasAccount) { _, has in
                if has { Task { await env.games.refresh() } }
            }
            .onChange(of: env.account.needsName) { _, needs in showName = needs }
            .onAppear { showName = env.account.needsName }
            .sheet(isPresented: $showName) { DisplayNameSheet() }
            .sheet(isPresented: $showStart) { StartGameSheet(facility: currentCourt) }
            .sheet(isPresented: $showScore) { ScoreEntrySheet(facility: currentCourt) }
            .sheet(item: Binding(get: { weatherShown.map(IdentifiedWeather.init) }, set: { weatherShown = $0?.weather })) {
                WeatherSheet(title: currentCourt?.name ?? "Weather", weather: $0.weather)
            }
        }
    }

    private var weeklySection: some View {
        Section {
            HStack(spacing: 0) {
                stat(Format.playTime(env.games.weeklyMinutes), "at courts this week", "clock.fill")
                Divider()
                stat("\(env.games.gamesThisWeek)", "games this week", "figure.pickleball")
                Divider()
                stat(ratingText, "Dinksy rating", "chart.line.uptrend.xyaxis")
            }
            .padding(.vertical, 6)
        }
    }

    /// The court you're at: its chat and its weather, one tap away.
    @ViewBuilder private var courtSection: some View {
        if let court = currentCourt {
            Section("At \(court.name)") {
                NavigationLink {
                    CourtBoardView(facility: court)
                        .onAppear { env.log("chat_opened", facilityID: court.id, props: ["from": .string("play_tab")]) }
                } label: {
                    Label("Court chat", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .accessibilityIdentifier("playCourtChat")
                CourtWeatherRow(facility: court) { w in
                    weatherShown = w
                    env.log("weather_opened", facilityID: court.id, props: ["from": .string("play_tab")])
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }
        }
    }

    private var ratingText: String {
        guard let r = env.account.profile?.rating else { return "—" }
        return RatingDisplay.band(forRating: r).displayName
    }

    private func stat(_ value: String, _ label: String, _ symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(Theme.accent)
            Text(value).font(.headline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var activeSection: some View {
        if let game = env.games.active {
            Section("Game in progress") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(game.facilityName ?? "Pickleball game", systemImage: game.isChallenge ? "flag.2.crossed.fill" : "figure.pickleball")
                            .font(.headline)
                        Spacer()
                        TimelineView(.periodic(from: game.startedAt, by: 1)) { ctx in
                            Text(Duration.seconds(ctx.date.timeIntervalSince(game.startedAt)).formatted(.time(pattern: .minuteSecond)))
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    Text(teamsLine(game)).font(.subheadline).foregroundStyle(.secondary)
                }
                Button { showScore = true } label: { Label("Finish & enter score", systemImage: "checkmark.circle.fill") }
                    .buttonStyle(PrimaryButtonStyle())
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .accessibilityIdentifier("finishGame")
                Button("Cancel game", role: .destructive) { env.games.cancelActive() }
            }
        } else {
            Section {
                Button { showStart = true } label: {
                    Label(currentCourt.map { "Start a game at \($0.name)" } ?? "Start a game", systemImage: "play.circle.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                .accessibilityIdentifier("startGame")
            } footer: {
                Text("Players nearby are filled in automatically. Swap anyone with a tap.")
            }
        }
    }

    private func teamsLine(_ g: GameService.ActiveGame) -> String {
        let half = g.slotNames.count / 2
        return g.slotNames.prefix(half).joined(separator: " & ") + "  vs  " + g.slotNames.suffix(half).joined(separator: " & ")
    }

    @ViewBuilder private var confirmSection: some View {
        let pending = env.games.pendingConfirmations
        if !pending.isEmpty {
            Section("Confirm results") {
                ForEach(pending) { g in
                    VStack(alignment: .leading, spacing: 8) {
                        GameRow(game: g)
                        HStack {
                            Button("Confirm") { Task { await env.games.confirm(g, agree: true) } }.buttonStyle(.borderedProminent)
                            Button("Not right", role: .destructive) { Task { await env.games.confirm(g, agree: false) } }.buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var historySection: some View {
        Section("History") {
            if env.games.history.isEmpty {
                Text(env.games.isLoading ? "Loading…" : "No games yet. Start one at the courts!").foregroundStyle(.secondary)
            }
            ForEach(env.games.history.filter { !$0.needsMyConfirmation && $0.status != "in_progress" }) { g in
                NavigationLink { GameDetailView(game: g) } label: { GameRow(game: g) }
            }
        }
    }
}

struct GameRow: View {
    let game: GameSummary
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(game.didWin == true ? "W" : game.didWin == false ? "L" : "–")
                .font(.headline.weight(.heavy))
                .frame(width: 34, height: 34)
                .foregroundStyle(.white)
                .background(game.didWin == true ? Theme.available : game.didWin == false ? Theme.busy : Theme.unknown, in: Circle())
                .accessibilityLabel(game.didWin == true ? "Won" : game.didWin == false ? "Lost" : "No result")
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    if let a = game.myScore, let b = game.theirScore { Text("\(a)–\(b)").font(.headline).monospacedDigit() }
                    Text(game.format.displayName).font(.subheadline).foregroundStyle(.secondary)
                    if game.isChallenge { Image(systemName: "flag.2.crossed.fill").foregroundStyle(Theme.accent).accessibilityLabel("Challenge") }
                    Spacer()
                    if let c = game.myRatingChange { Text(String(format: "%+.0f", c)).font(.footnote.weight(.semibold)).foregroundStyle(c >= 0 ? Theme.available : Theme.busy) }
                }
                Text("vs " + game.opponents.map(\.name).joined(separator: " & ")).font(.subheadline).lineLimit(1)
                Text([game.facilityName, game.startedAt.formatted(date: .abbreviated, time: .shortened),
                      game.durationMinutes.map { "\($0) min" }, game.status == "pending" ? "awaiting confirmation" : (game.status == "disputed" ? "disputed" : nil)]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }
}

struct GameDetailView: View {
    let game: GameSummary
    @Environment(AppEnvironment.self) private var env
    @State private var stats: GameHealthStats?
    @State private var loaded = false

    var body: some View {
        List {
            Section { GameRow(game: game) }
            Section("Teams") {
                ForEach(["a", "b"], id: \.self) { team in
                    LabeledContent(team == game.myTeam ? "Your team" : "Opponents",
                                   value: game.players.filter { $0.team == team }.map { $0.isMe == true ? "You" : $0.name }.joined(separator: " & "))
                }
            }
            Section("Health") {
                if !env.preferences.healthEnabled {
                    Button("Connect Apple Health") {
                        Task { if await env.health.requestAccess() { env.preferences.healthEnabled = true; stats = await env.games.healthStats(for: game) } }
                    }
                } else if let stats {
                    if let kcal = stats.activeCalories { LabeledContent("Active calories", value: "\(Int(kcal)) kcal") }
                    if let hr = stats.averageHeartRate { LabeledContent("Average heart rate", value: "\(Int(hr)) bpm") }
                    Text("From \(stats.source)").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(loaded ? "No Apple Watch data for this game. Start a Pickleball workout on your watch to see calories and heart rate."
                                : "Loading…").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(game.facilityName ?? "Game")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            stats = await env.games.healthStats(for: game)
            loaded = true
        }
    }
}

struct ScoreEntrySheet: View {
    let facility: Facility?
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var mine = 11
    @State private var theirs = 7
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.Spacing.xl) {
                HStack(spacing: 24) {
                    scoreColumn("Your team", $mine, id: "myScore")
                    Text("–").font(.largeTitle.weight(.bold)).foregroundStyle(.secondary)
                    scoreColumn("Opponents", $theirs, id: "theirScore")
                }
                Text(mine == theirs ? "Scores can't be tied" : (mine > theirs ? "You won 🎉" : "Good game!"))
                    .font(.headline).foregroundStyle(mine == theirs ? Theme.busy : .primary)
                if let message { Text(message).font(.footnote).foregroundStyle(Theme.unavailable) }
                Button {
                    saving = true
                    Task {
                        do {
                            let status = try await env.games.finish(myScore: mine, theirScore: theirs, facility: facility)
                            Haptics.success()
                            message = nil
                            _ = status
                            dismiss()
                        } catch {
                            message = (error as? LocalizedError)?.errorDescription ?? "Couldn't save the score."
                        }
                        saving = false
                    }
                } label: { if saving { ProgressView().tint(.white) } else { Text("Save result") } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(mine == theirs || saving)
                    .accessibilityIdentifier("saveScore")
                Text("Other registered players get a request to confirm the score. Ratings update once confirmed.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding()
            .navigationTitle("Final score")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func scoreColumn(_ title: String, _ value: Binding<Int>, id: String) -> some View {
        VStack(spacing: 10) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Text("\(value.wrappedValue)").font(.system(size: 56, weight: .bold, design: .rounded)).monospacedDigit()
                .accessibilityIdentifier(id)
            HStack(spacing: 12) {
                Button { if value.wrappedValue > 0 { value.wrappedValue -= 1; Haptics.select() } } label: {
                    Image(systemName: "minus").frame(width: 48, height: 48).background(Theme.cardBackground, in: Circle())
                }
                .accessibilityLabel("\(title) minus one")
                Button { if value.wrappedValue < 99 { value.wrappedValue += 1; Haptics.select() } } label: {
                    Image(systemName: "plus").frame(width: 48, height: 48).background(Theme.cardBackground, in: Circle())
                }
                .accessibilityLabel("\(title) plus one")
            }
            .font(.title3.weight(.semibold))
        }
    }
}
