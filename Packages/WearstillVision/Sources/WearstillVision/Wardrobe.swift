import Foundation

/// A confirmed look at a garment that later photos are compared with.
public struct GarmentReference: Codable, Identifiable, Sendable {
    public enum Source: String, Codable, Sendable { case firstSighting, confirmedByUser }
    public var id = UUID()
    public var outfitID: UUID
    public var descriptor: GarmentDescriptor
    public var source: Source
}

public struct Garment: Codable, Identifiable, Sendable {
    public var id = UUID()
    public var customName: String?
    public var slot: GarmentSlot
    public var category: String
    public var colorName: String
    public var addedAt: Date
    public var references: [GarmentReference]
    /// Detection whose cut-out represents the garment.
    public var coverID: UUID
    public var name: String { customName ?? "\(colorName) \(category.lowercased())" }
}

/// One piece in one outfit. Wear counts are always derived from these links, never stored.
public struct WornPiece: Codable, Identifiable, Sendable {
    public enum Decision: String, Codable, Sendable { case automatic, confirmed, new, corrected }
    /// Same as the detection and the piece on The Form.
    public var id: UUID
    public var garmentID: UUID
    public var slot: GarmentSlot
    public var decision: Decision
    public var score: Float?
    public var descriptor: GarmentDescriptor
}

public struct Outfit: Codable, Identifiable, Sendable {
    public var id = UUID()
    public var capturedAt: Date
    /// The wearer's local calendar day at capture. Fixed, so travel never moves an outfit.
    public var day: String
    public var timeZone: String
    public var pieces: [WornPiece]
    public var notes: [String]
    public var isFaithful: Bool

    public static func day(of date: Date, in zone: TimeZone) -> String {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone
        let d = c.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", d.year!, d.month!, d.day!)
    }
}

/// What to do with one detected piece when an outfit is saved.
public enum Resolution: Sendable, Equatable {
    case automatic(UUID, Float), confirmed(UUID), new
}

public struct SightedPiece: Sendable {
    public var id: UUID, slot: GarmentSlot, descriptor: GarmentDescriptor
    public init(id: UUID, slot: GarmentSlot, descriptor: GarmentDescriptor) { self.id = id; self.slot = slot; self.descriptor = descriptor }
}

/// The whole recorded wardrobe as a value: easy to test, easy to save.
public struct Wardrobe: Codable, Sendable {
    public static let maxReferences = 8
    public var schema = 1
    public private(set) var garments: [Garment] = []
    public private(set) var outfits: [Outfit] = []
    public init() {}

    // MARK: Reading

    public func garment(_ id: UUID) -> Garment? { garments.first { $0.id == id } }
    public func outfits(with garmentID: UUID) -> [Outfit] { outfits.filter { $0.pieces.contains { $0.garmentID == garmentID } }.sorted { $0.capturedAt > $1.capturedAt } }
    /// Days worn. Two photos on one day, or two detections in one photo, count once.
    public func wearCount(_ garmentID: UUID) -> Int { Set(outfits(with: garmentID).map(\.day)).count }

    public func rank(_ d: GarmentDescriptor, slot: GarmentSlot, matcher: GarmentMatcher, excluding: Set<UUID> = []) -> [MatchCandidate] {
        matcher.rank(d, in: garments.filter { $0.slot.family == slot.family && !excluding.contains($0.id) }.map { ($0.id, $0.references.map(\.descriptor)) })
    }

    // MARK: Writing

    @discardableResult
    public mutating func record(outfitID: UUID = UUID(), at date: Date, zone: TimeZone = .current, sightings: [(SightedPiece, Resolution)], notes: [String] = [], isFaithful: Bool = true) -> Outfit {
        // A retried save replaces itself instead of counting twice.
        if outfits.contains(where: { $0.id == outfitID }) { deleteOutfit(outfitID) }
        var pieces: [WornPiece] = []
        for (s, resolution) in sightings {
            var piece = WornPiece(id: s.id, garmentID: UUID(), slot: s.slot, decision: .new, score: nil, descriptor: s.descriptor)
            switch resolution {
            case .automatic(let id, let score) where garment(id) != nil:
                // Linked, but never used as a reference: a wrong guess must not teach the next one.
                piece.garmentID = id; piece.decision = .automatic; piece.score = score
            case .confirmed(let id) where garment(id) != nil:
                piece.garmentID = id; piece.decision = .confirmed
                addReference(s.descriptor, outfitID, to: id)
            default:
                piece.garmentID = create(s, outfitID, date)
            }
            pieces.append(piece)
        }
        let outfit = Outfit(id: outfitID, capturedAt: date, day: Outfit.day(of: date, in: zone), timeZone: zone.identifier, pieces: pieces, notes: notes, isFaithful: isFaithful)
        outfits.append(outfit)
        return outfit
    }

    /// Corrects one piece: links it to another garment, or splits it off as a new one when `target` is nil.
    public mutating func reassign(piece pieceID: UUID, in outfitID: UUID, to target: UUID?) {
        guard let o = outfits.firstIndex(where: { $0.id == outfitID }), let p = outfits[o].pieces.firstIndex(where: { $0.id == pieceID }) else { return }
        let piece = outfits[o].pieces[p], old = piece.garmentID
        if let target { guard target != old, garment(target) != nil else { return } }
        dropReferences(matching: piece.descriptor, outfitID, from: old)
        if let target { outfits[o].pieces[p].garmentID = target; addReference(piece.descriptor, outfitID, to: target) }
        else { outfits[o].pieces[p].garmentID = create(SightedPiece(id: piece.id, slot: piece.slot, descriptor: piece.descriptor), outfitID, outfits[o].capturedAt) }
        outfits[o].pieces[p].decision = .corrected; outfits[o].pieces[p].score = nil
        tidy()
    }

    /// The person agrees with an automatic match, so it may now teach the recogniser.
    public mutating func confirm(piece pieceID: UUID, in outfitID: UUID) {
        guard let o = outfits.firstIndex(where: { $0.id == outfitID }), let p = outfits[o].pieces.firstIndex(where: { $0.id == pieceID && $0.decision == .automatic }) else { return }
        outfits[o].pieces[p].decision = .confirmed
        addReference(outfits[o].pieces[p].descriptor, outfitID, to: outfits[o].pieces[p].garmentID)
    }

    /// Two entries were the same garment all along. All history moves to `keep`.
    public mutating func merge(_ duplicate: UUID, into keep: UUID) {
        guard duplicate != keep, let d = garment(duplicate), let k = garments.firstIndex(where: { $0.id == keep }) else { return }
        for o in outfits.indices { for p in outfits[o].pieces.indices where outfits[o].pieces[p].garmentID == duplicate { outfits[o].pieces[p].garmentID = keep } }
        garments[k].references = Array((garments[k].references + d.references).suffix(Self.maxReferences))
        garments[k].addedAt = min(garments[k].addedAt, d.addedAt)
        garments[k].customName = garments[k].customName ?? d.customName
        garments.removeAll { $0.id == duplicate }
    }

    public mutating func update(_ id: UUID, name: String?, category: String) {
        guard let i = garments.firstIndex(where: { $0.id == id }) else { return }
        let n = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        garments[i].customName = n.isEmpty ? nil : String(n.prefix(60)); garments[i].category = category
    }

    public mutating func deleteOutfit(_ id: UUID) {
        outfits.removeAll { $0.id == id }
        for g in garments.indices { garments[g].references.removeAll { $0.outfitID == id } }
        tidy()
    }

    // MARK: Internals

    private mutating func create(_ s: SightedPiece, _ outfitID: UUID, _ date: Date) -> UUID {
        let g = Garment(slot: s.slot, category: s.descriptor.categories.first?.name ?? s.slot.title, colorName: s.descriptor.color.name, addedAt: date,
                        references: [GarmentReference(outfitID: outfitID, descriptor: s.descriptor, source: .firstSighting)], coverID: s.id)
        garments.append(g); return g.id
    }

    private mutating func addReference(_ d: GarmentDescriptor, _ outfitID: UUID, to id: UUID) {
        guard let i = garments.firstIndex(where: { $0.id == id }) else { return }
        garments[i].references.append(GarmentReference(outfitID: outfitID, descriptor: d, source: .confirmedByUser))
        // Keep the first sighting and the most recent confirmations.
        if garments[i].references.count > Self.maxReferences { garments[i].references.remove(at: 1) }
    }

    private mutating func dropReferences(matching d: GarmentDescriptor, _ outfitID: UUID, from id: UUID) {
        guard let i = garments.firstIndex(where: { $0.id == id }) else { return }
        garments[i].references.removeAll { $0.outfitID == outfitID && $0.descriptor.instance == d.instance }
    }

    /// Garments exist only through outfits; ones no outfit uses disappear, and every survivor keeps a reference and a cover.
    private mutating func tidy() {
        let used = Dictionary(grouping: outfits.flatMap { o in o.pieces.map { (o, $0) } }, by: { $0.1.garmentID })
        garments.removeAll { used[$0.id] == nil }
        for i in garments.indices {
            let worn = used[garments[i].id]!.sorted { $0.0.capturedAt < $1.0.capturedAt }
            if garments[i].references.isEmpty { garments[i].references = [GarmentReference(outfitID: worn[0].0.id, descriptor: worn[0].1.descriptor, source: .firstSighting)] }
            if !worn.contains(where: { $0.1.id == garments[i].coverID }) { garments[i].coverID = worn[0].1.id }
        }
    }
}
