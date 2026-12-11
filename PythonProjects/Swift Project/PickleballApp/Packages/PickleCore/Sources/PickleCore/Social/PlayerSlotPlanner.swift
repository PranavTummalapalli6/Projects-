import Foundation

public enum GameFormat: String, Codable, CaseIterable, Hashable, Sendable {
    case singles, doubles
    public var playerCount: Int { self == .singles ? 2 : 4 }
    public var displayName: String { rawValue.capitalized }
}

/// Someone who could be put into a game: friends, people detected nearby, recent check-ins at the court.
public struct PlayerCandidate: Codable, Hashable, Sendable, Identifiable {
    public var userID: UUID
    public var displayName: String
    public var isFriend: Bool
    /// Detected over Bluetooth on the "start game" screen right now.
    public var nearby: Bool
    public var lastSeenMinutes: Double?
    public var id: UUID { userID }

    public init(userID: UUID, displayName: String, isFriend: Bool, nearby: Bool, lastSeenMinutes: Double? = nil) {
        self.userID = userID; self.displayName = displayName; self.isFriend = isFriend
        self.nearby = nearby; self.lastSeenMinutes = lastSeenMinutes
    }
}

public enum PlayerSlot: Hashable, Sendable {
    case me
    case player(PlayerCandidate)
    case guest(String)

    public var label: String {
        switch self {
        case .me: "You"
        case .player(let c): c.displayName
        case .guest(let name): name
        }
    }
    public var userID: UUID? { if case .player(let c) = self { c.userID } else { nil } }
}

/// How an invited friend joins a game. In singles there is only one other player, so a partner invite
/// becomes an opponent automatically.
public enum FriendRole: String, Codable, CaseIterable, Hashable, Sendable {
    case partner, opponent
    public func effective(for format: GameFormat) -> FriendRole { format == .singles ? .opponent : self }
}

/// Fills the other 1 (singles) or 3 (doubles) slots automatically. Slot order: [me, partner, opponent, opponent]
/// for doubles and [me, opponent] for singles (teams: A = first half).
///  - An invited friend goes on your team (partner, doubles only) or the opposing team (challenge).
///  - Then the closest people: nearby friends, nearby players, friends checked in here, recent check-ins.
///  - Remaining slots are guests ("Guest 2", …) that the player can rename or swap.
public enum PlayerSlotPlanner {
    public static func rank(_ candidates: [PlayerCandidate]) -> [PlayerCandidate] {
        candidates.sorted { a, b in
            func tier(_ c: PlayerCandidate) -> Int {
                switch (c.nearby, c.isFriend) {
                case (true, true): 0
                case (true, false): 1
                case (false, true): 2
                case (false, false): 3
                }
            }
            if tier(a) != tier(b) { return tier(a) < tier(b) }
            return (a.lastSeenMinutes ?? .infinity) < (b.lastSeenMinutes ?? .infinity)
        }
    }

    public static func plan(format: GameFormat, challenge: PlayerCandidate? = nil, candidates: [PlayerCandidate]) -> [PlayerSlot] {
        plan(format: format, friend: challenge, role: .opponent, candidates: candidates)
    }

    public static func plan(format: GameFormat, friend: PlayerCandidate?, role: FriendRole, candidates: [PlayerCandidate]) -> [PlayerSlot] {
        var slots = [PlayerSlot](repeating: .guest(""), count: format.playerCount)
        slots[0] = .me
        var pool = rank(candidates.filter { $0.userID != friend?.userID })
        if let friend {
            let slot = role.effective(for: format) == .partner ? 1 : (format == .singles ? 1 : 2)
            slots[slot] = .player(friend)
        }
        for i in 1..<format.playerCount where slots[i] == .guest("") {
            if !pool.isEmpty { slots[i] = .player(pool.removeFirst()) } else { slots[i] = .guest("Guest \(i + 1)") }
        }
        return slots
    }

    /// Whether the planner had more good candidates than open slots (the UI then offers "Not right? Swap").
    public static func hasAlternatives(format: GameFormat, challenge: PlayerCandidate?, candidates: [PlayerCandidate]) -> Bool {
        candidates.filter { $0.userID != challenge?.userID }.count > format.playerCount - 1 - (challenge == nil ? 0 : 1)
    }

    public static func team(ofSlot i: Int, format: GameFormat) -> String {
        format == .singles ? (i == 0 ? "a" : "b") : (i < 2 ? "a" : "b")
    }
}

/// Game-result rating (Elo-style, maintained by the server) shown as the familiar rating band.
public enum RatingDisplay {
    public static func band(forRating r: Double) -> SkillBand {
        let anchors: [(Double, SkillBand)] = [(800, .beginner), (900, .b20_25), (1000, .b25_30), (1100, .b30_35),
                                              (1200, .b35_40), (1300, .b40_45), (1400, .b45plus)]
        return anchors.min { abs($0.0 - r) < abs($1.0 - r) }!.1
    }
}
