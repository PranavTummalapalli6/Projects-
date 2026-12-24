import ImageIO
import CoreGraphics
import Foundation
import Testing
@testable import WearstillVision

/// A made-up descriptor: `seed` decides identity, `noise` how different this photo looks.
func descriptor(_ seed: UInt64, noise: Float = 0, category: String = "Hoodie", salt: UInt64 = 1) -> GarmentDescriptor {
    func vector(_ n: Int, _ k: UInt64) -> [Float] {
        var a = seed &* 6364136223846793005 &+ k, b = salt &* 2862933555777941757 &+ k &+ 7
        func next(_ s: inout UInt64) -> Float { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Float(s % 2000) / 1000 - 1 }
        let v = (0..<n).map { _ in next(&a) + noise * next(&b) }, l = sqrt(v.reduce(0) { $0 + $1 * $1 })
        return v.map { $0 / l }
    }
    var h = [Float](repeating: 0, count: 72); h[Int(seed % 8)] = 1; h[8 + Int(seed % 64)] = 1
    return GarmentDescriptor(instance: vector(384, 1) + vector(384, 2), instanceMirrored: vector(384, 3) + vector(384, 4), semantics: vector(768, 5),
                             histogram: h, color: LabColor(l: 10, a: 0, b: 0), categories: [CategoryGuess(name: category, confidence: 0.9)])
}
func sight(_ d: GarmentDescriptor, _ slot: GarmentSlot = .upper) -> SightedPiece { SightedPiece(id: UUID(), slot: slot, descriptor: d) }
let day0 = Date(timeIntervalSince1970: 1_798_000_000), day: TimeInterval = 86_400

@Suite struct Matching {
    let matcher = GarmentMatcher()

    @Test func sameGarmentIsAutomatic() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new), (sight(descriptor(2)), .new)])
        let r = w.rank(descriptor(1, noise: 0.15), slot: .upper, matcher: matcher)
        guard case .confident(let c) = matcher.outcome(for: r, slot: .upper) else { Issue.record("expected automatic"); return }
        #expect(c.garmentID == w.garments[0].id)
    }
    @Test func twinsAreAskedAbout() {
        // Two nearly identical shirts: both score high, so the app must not choose.
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new), (sight(descriptor(1, noise: 0.05)), .new)])
        let r = w.rank(descriptor(1, noise: 0.05, salt: 9), slot: .upper, matcher: matcher)
        guard case .uncertain(let c) = matcher.outcome(for: r, slot: .upper) else { Issue.record("expected a question"); return }
        #expect(c.count == 2)
    }
    @Test func strangerIsNew() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)])
        guard case .new = matcher.outcome(for: w.rank(descriptor(50), slot: .upper, matcher: matcher), slot: .upper) else { Issue.record("expected new"); return }
    }
    @Test func unreliableCutoutsNeverLinkThemselves() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)])
        guard case .uncertain = matcher.outcome(for: w.rank(descriptor(1), slot: .upper, matcher: matcher), slot: .upper, reliable: false) else { Issue.record("expected a question"); return }
    }
    @Test func bottomsNeedMore() {
        let c = [MatchCandidate(garmentID: UUID(), score: 0.9)]
        guard case .confident = matcher.outcome(for: c, slot: .upper), case .uncertain = matcher.outcome(for: c, slot: .lower) else { Issue.record("thresholds"); return }
    }
    @Test func onlySameFamilyIsCompared() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1), .lower), .new)])
        #expect(w.rank(descriptor(1), slot: .upper, matcher: matcher).isEmpty)
        #expect(!w.rank(descriptor(1), slot: .lower, matcher: matcher).isEmpty)
    }
    @Test func otherModelVersionsAreNeverCompared() {
        var old = descriptor(1); old.instanceVersion = "older"
        #expect(matcher.similarity(descriptor(1), old) == nil)
    }
    @Test func mirrorSelfieMatches() {
        let a = descriptor(1); var b = a; swap(&b.instance, &b.instanceMirrored)
        #expect(matcher.similarity(b, a)!.cls > 0.99)
    }
}

@Suite struct WardrobeRules {
    @Test func wearsAreDerivedPerDay() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)])
        let g = w.garments[0].id
        w.record(at: day0 + 60, sightings: [(sight(descriptor(1)), .confirmed(g))])
        #expect(w.wearCount(g) == 1)
        w.record(at: day0 + day, sightings: [(sight(descriptor(1)), .automatic(g, 0.9)), (sight(descriptor(1)), .confirmed(g))])
        #expect(w.wearCount(g) == 2)
    }
    @Test func retriedSaveCountsOnce() {
        var w = Wardrobe(); let id = UUID(), s = sight(descriptor(1))
        w.record(outfitID: id, at: day0, sightings: [(s, .new)]); w.record(outfitID: id, at: day0, sightings: [(s, .new)])
        #expect(w.outfits.count == 1 && w.garments.count == 1)
    }
    @Test func automaticLinksDoNotTeach() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)])
        let g = w.garments[0].id, s = sight(descriptor(1, noise: 0.2)), o = w.record(at: day0 + day, sightings: [(s, .automatic(g, 0.9))])
        #expect(w.garment(g)!.references.count == 1)
        w.confirm(piece: s.id, in: o.id)
        #expect(w.garment(g)!.references.count == 2)
    }
    @Test func splittingUndoesAWrongMatch() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)])
        let g = w.garments[0].id, s = sight(descriptor(2)), o = w.record(at: day0 + day, sightings: [(s, .confirmed(g))])
        w.reassign(piece: s.id, in: o.id, to: nil)
        #expect(w.garments.count == 2 && w.wearCount(g) == 1)
        #expect(w.garment(g)!.references.count == 1)
        let split = w.garments.first { $0.id != g }!
        #expect(w.wearCount(split.id) == 1)
        // The corrected memory now recognises the second garment as itself.
        #expect(w.rank(descriptor(2, noise: 0.1), slot: .upper, matcher: GarmentMatcher()).first?.garmentID == split.id)
    }
    @Test func mergeKeepsAllHistory() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)]); w.record(at: day0 + day, sightings: [(sight(descriptor(1, noise: 0.5)), .new)])
        let a = w.garments[0].id, b = w.garments[1].id
        w.merge(b, into: a)
        #expect(w.garments.count == 1 && w.wearCount(a) == 2 && w.garment(a)!.references.count == 2)
    }
    @Test func deletingAnOutfitRemovesItsWearsAndOrphans() {
        var w = Wardrobe(); let first = w.record(at: day0, sightings: [(sight(descriptor(1)), .new), (sight(descriptor(3), .lower), .new)])
        let g = w.garments[0].id; w.record(at: day0 + day, sightings: [(sight(descriptor(1)), .automatic(g, 0.9))])
        w.deleteOutfit(first.id)
        #expect(w.garments.map(\.id) == [g] && w.wearCount(g) == 1)
        #expect(w.garments[0].references.count == 1 && w.outfits[0].pieces.map(\.id).contains(w.garments[0].coverID))
    }
    @Test func reassigningToTheSameGarmentChangesNothing() {
        var w = Wardrobe(); let s = sight(descriptor(1)), o = w.record(at: day0, sightings: [(s, .new)])
        w.reassign(piece: s.id, in: o.id, to: w.garments[0].id)
        #expect(w.garments.count == 1 && w.outfits[0].pieces[0].decision == .new)
    }
    @Test func referencesAreCapped() {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)]); let g = w.garments[0].id
        for i in 1...20 { w.record(at: day0 + Double(i) * day, sightings: [(sight(descriptor(1, noise: 0.1, salt: UInt64(i))), .confirmed(g))]) }
        #expect(w.garment(g)!.references.count == Wardrobe.maxReferences && w.garment(g)!.references[0].source == .firstSighting)
    }
    @Test func dayFollowsTheWearersTimeZone() {
        let t = ISO8601DateFormatter().date(from: "2026-03-08T05:30:00Z")!
        #expect(Outfit.day(of: t, in: TimeZone(identifier: "America/New_York")!) == "2026-03-08")
        #expect(Outfit.day(of: t, in: TimeZone(identifier: "America/Los_Angeles")!) == "2026-03-07")
    }
    @Test func survivesSaving() throws {
        var w = Wardrobe(); w.record(at: day0, sightings: [(sight(descriptor(1)), .new)])
        let back = try JSONDecoder().decode(Wardrobe.self, from: JSONEncoder().encode(w))
        #expect(back.garments[0].id == w.garments[0].id && back.outfits[0].pieces[0].descriptor.instance == w.outfits[0].pieces[0].descriptor.instance)
    }
}

@Suite struct Rendering {
    /// A flat test photo: a red top over blue trousers on a simple standing pose.
    func analysis(tilt: CGFloat = 0) -> OutfitAnalysis {
        let W = 700, H = 1400; var r = Raster(width: W, height: H), top = Plane(width: W, height: H), low = Plane(width: W, height: H)
        for y in 0..<H { for x in 0..<W {
            let i = y * W + x, t = abs(x - 350) < 150 && y > 280 && y < 690, l = abs(x - 350) < 130 && y >= 690 && y < 1250
            r.pixels[i * 4] = t ? 200 : 30; r.pixels[i * 4 + 1] = 30; r.pixels[i * 4 + 2] = l ? 200 : 30; r.pixels[i * 4 + 3] = 255
            if t { top.v[i] = 1 }; if l { low.v[i] = 1 }
        } }
        let pose = Pose(points: [.nose: .init(x: 350, y: 150), .shoulderA: .init(x: 250, y: 320), .shoulderB: .init(x: 450, y: 320), .elbowA: .init(x: 235, y: 480), .elbowB: .init(x: 465, y: 480),
                                 .hipA: .init(x: 295, y: 680), .hipB: .init(x: 405, y: 680), .kneeA: .init(x: 285, y: 960), .kneeB: .init(x: 415, y: 960), .ankleA: .init(x: 280, y: 1240), .ankleB: .init(x: 420, y: 1240)])
        let g = [DetectedGarment(id: UUID(), slot: .lower, mask: low, bounds: low.bounds()!, segmentationScore: 1, isPartial: false),
                 DetectedGarment(id: UUID(), slot: .upper, mask: top, bounds: top.bounds()!, segmentationScore: 1, isPartial: false)]
        return OutfitAnalysis(image: r.cgImage, raster: r, pose: pose, garments: g, timings: [:], advice: [])
    }
    @Test func tapsFindTheRightPiece() {
        for style in MannequinStyle.allCases {
            let a = analysis(), f = FormRenderer.render(a, style: style)
            #expect(f.isFaithful && f.pieces.count == 2)
            #expect(f.piece(at: CGPoint(x: 450, y: 560))?.id == a.garments[1].id)
            #expect(f.piece(at: CGPoint(x: 385, y: 1000))?.id == a.garments[0].id)
            #expect(f.piece(at: CGPoint(x: 450, y: 120)) == nil)
        }
    }
    @Test func savedRenderKeepsItsTapRegions() {
        let f = FormRenderer.render(analysis(), style: .neutral), g = FormRender(mannequin: f.mannequin, pieces: f.pieces, notes: [], isFaithful: true)
        for p in [CGPoint(x: 450, y: 560), .init(x: 385, y: 1000)] { #expect(f.piece(at: p)?.id == g.piece(at: p)?.id) }
    }
    @Test func clothKeepsItsColour() {
        let f = FormRenderer.render(analysis(), style: .neutral), r = Raster(f.composite, width: Mannequin.width, height: Mannequin.height)
        let i = (560 * Mannequin.width + 450) * 4
        #expect(r.pixels[i] > 185 && r.pixels[i + 1] < 45)
    }
    @Test func croppedPhotoSaysSo() {
        var a = analysis(); a = OutfitAnalysis(image: a.image, raster: a.raster, pose: Pose(points: [.nose: .init(x: 1, y: 1)]), garments: a.garments, timings: [:], advice: [])
        let f = FormRenderer.render(a, style: .neutral); #expect(!f.isFaithful && !f.notes.isEmpty)
    }
    @Test func adviceNoticesMissingFeet() {
        var p = analysis().pose; let s = CGSize(width: 700, height: 1400)
        #expect(CaptureAdvice.check(pose: p, size: s, brightness: 0.5).isEmpty)
        p.points[.ankleA] = nil; p.points[.ankleB] = nil
        #expect(CaptureAdvice.check(pose: p, size: s, brightness: 0.05) == [.tooDark, .feetMissing])
    }
}

@Test func photoDateComesFromThePhoto() throws {
    let c = CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    func photo(_ stamp: String?) -> Data {
        let d = NSMutableData(), t = CGImageDestinationCreateWithData(d, "public.jpeg" as CFString, 1, nil)!
        let exif = stamp.map { [kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: $0]] }
        CGImageDestinationAddImage(t, c.makeImage()!, exif as CFDictionary?); CGImageDestinationFinalize(t)
        return d as Data
    }
    let day = try #require(ImageFile.captureDate(photo("2026:12:01 08:30:00")))
    #expect(Calendar.current.dateComponents([.year, .month, .day, .hour], from: day) == DateComponents(year: 2026, month: 12, day: 1, hour: 8))
    #expect(ImageFile.captureDate(photo(nil)) == nil)
    #expect(ImageFile.captureDate(photo("2199:01:01 00:00:00")) == nil)
}
