import CoreGraphics
import Foundation
import Observation
import WearstillVision

/// A processed photo waiting for the person to look it over.
struct Draft: Identifiable {
    let id = UUID()
    let analysis: OutfitAnalysis
    let render: FormRender
    let cutouts: [UUID: CGImage]
    let capturedAt: Date
    var outcomes: [UUID: MatchOutcome]
    var choices: [UUID: Resolution]
    var unanswered: [UUID] { analysis.garments.map(\.id).filter { choices[$0] == nil } }
}

@MainActor @Observable
final class Studio {
    enum Engine: Equatable { case loading, ready, failed(String) }
    enum Work: Equatable { case idle, working, failed(String) }

    private(set) var engine = Engine.loading
    private(set) var work = Work.idle
    private(set) var wardrobe = Wardrobe()
    private(set) var latest: (outfit: Outfit, render: FormRender)?
    private(set) var check: SelfCheck?
    private(set) var units = ""
    private(set) var lastTimings: [String: Double] = [:]
    var draft: Draft?
    var style = MannequinStyle(rawValue: UserDefaults.standard.string(forKey: "mannequin") ?? "") ?? .neutral {
        didSet { UserDefaults.standard.set(style.rawValue, forKey: "mannequin") }
    }

    let library = Library()
    let matcher = GarmentMatcher()
    private var analyzer: OutfitAnalyzer?
    private var task: Task<Void, Never>?
    private var started = false
    #if targetEnvironment(simulator)
    private var replay: [String] = []
    private func replayed() throws -> OutfitAnalysis? {
        guard !replay.isEmpty else { return nil }
        return try JSONDecoder().decode(AnalysisArchive.self, from: Data(contentsOf: URL(filePath: replay.removeFirst()))).analysis()
    }
    #endif

    func start() async {
        guard !started else { return }
        started = true
        do {
            wardrobe = try await library.loadWardrobe()
            await showLatest()
        } catch { work = .failed("Your saved wardrobe could not be opened. It has not been changed.") }
        #if targetEnvironment(simulator)
        if let i = CommandLine.arguments.firstIndex(of: "-WearstillReplay") {
            replay = CommandLine.arguments.dropFirst(i + 1).filter { $0.hasSuffix(".analysis") }
            units = "Replay of Mac results"; engine = .ready; return
        }
        #endif
        do {
            let (a, c, u) = try await Task.detached(priority: .userInitiated) { try Engine.load() }.value
            analyzer = a; check = c; units = u; engine = .ready
            if CommandLine.arguments.contains("-WearstillBenchmark") { await Benchmark.run(a, check: c, units: u) }
        } catch { engine = .failed(error.localizedDescription) }
    }

    private func showLatest() async {
        guard let o = wardrobe.outfits.max(by: { $0.capturedAt < $1.capturedAt }), let r = await library.render(o.id) else { latest = nil; return }
        latest = (o, r)
    }

    // MARK: Capture

    func process(_ data: Data, at date: Date = .now) {
        #if targetEnvironment(simulator)
        let recorded: OutfitAnalysis? = try? replayed()
        #else
        let recorded: OutfitAnalysis? = nil
        #endif
        let analyzer = analyzer
        guard recorded != nil || analyzer != nil else { return }
        task?.cancel(); work = .working
        let style = style
        task = Task {
            do {
                let analysis: OutfitAnalysis
                if let recorded { analysis = recorded } else {
                    guard let analyzer else { return }
                    let image = try await Task.detached { try ImageFile.load(data) }.value
                    analysis = try await analyzer.analyze(image)
                }
                try Task.checkCancellation()
                let (render, cutouts) = await Task.detached(priority: .userInitiated) {
                    (FormRenderer.render(analysis, style: style), Dictionary(uniqueKeysWithValues: analysis.garments.map { ($0.id, $0.cutout(from: analysis.raster)) }))
                }.value
                try Task.checkCancellation()
                lastTimings = analysis.timings
                guard !analysis.garments.isEmpty else { work = .failed(analysis.advice.first?.message ?? "No clothing could be picked out. Try a brighter, full-length photo."); return }
                var outcomes: [UUID: MatchOutcome] = [:], choices: [UUID: Resolution] = [:], taken: Set<UUID> = []
                for g in analysis.garments {
                    guard let d = g.descriptor else { continue }
                    let ranked = wardrobe.rank(d, slot: g.slot, matcher: matcher, excluding: taken)
                    let outcome = matcher.outcome(for: ranked, slot: g.slot, reliable: !g.isPartial)
                    outcomes[g.id] = outcome
                    switch outcome {
                    case .confident(let c): choices[g.id] = .automatic(c.garmentID, c.score); taken.insert(c.garmentID)
                    case .new: choices[g.id] = .new
                    case .uncertain: break
                    }
                }
                draft = Draft(analysis: analysis, render: render, cutouts: cutouts, capturedAt: date, outcomes: outcomes, choices: choices)
                work = .idle
            } catch is CancellationError { work = .idle } catch { work = .failed(error.localizedDescription) }
        }
    }

    func cancel() { task?.cancel(); work = .idle }
    func dismissError() { if case .failed = work { work = .idle } }

    func save(_ d: Draft) async {
        guard d.unanswered.isEmpty else { return }
        do {
            try await library.store(d.render, style: style, photo: d.analysis.image, cutouts: d.cutouts, outfit: d.id)
            var next = wardrobe
            next.record(outfitID: d.id, at: d.capturedAt, sightings: d.analysis.garments.compactMap { g in
                g.descriptor.map { (SightedPiece(id: g.id, slot: g.slot, descriptor: $0), d.choices[g.id] ?? .new) }
            }, notes: d.render.notes, isFaithful: d.render.isFaithful)
            try await library.save(next)
            wardrobe = next; draft = nil
            await showLatest()
        } catch { work = .failed("The outfit could not be saved. Check that your iPhone has free space, then try again."); draft = nil }
    }

    // MARK: Corrections

    func edit(_ change: (inout Wardrobe) -> Void) {
        var next = wardrobe; change(&next); let new = next
        wardrobe = new
        Task {
            do { try await library.save(new); await showLatest() } catch { work = .failed("That change could not be saved.") }
        }
    }

    func cover(_ g: Garment) async -> CGImage? {
        guard let o = wardrobe.outfits.first(where: { $0.pieces.contains { $0.id == g.coverID } }) else { return nil }
        return await library.cutout(g.coverID, outfit: o.id)
    }
}

extension Studio.Engine {
    /// Loads the networks and proves this device computes them correctly, falling back to slower
    /// processors if it does not.
    nonisolated static func load() throws -> (OutfitAnalyzer, SelfCheck, String) {
        guard let url = Bundle.main.url(forResource: "golden", withExtension: "json") else { throw VisionError.modelMissing("self-check") }
        let golden = try JSONDecoder().decode(SelfCheck.Golden.self, from: Data(contentsOf: url))
        #if targetEnvironment(simulator)
        let options: [(MLUnits, String)] = [(.cpuOnly, "CPU")]
        #else
        let options: [(MLUnits, String)] = [(.all, "All processors"), (.cpuAndNeuralEngine, "Neural Engine"), (.cpuOnly, "CPU")]
        #endif
        var last: SelfCheck?
        for (units, name) in options {
            let models = try VisionModels(computeUnits: units), c = try SelfCheck.run(models, golden: golden)
            if c.passed { return (OutfitAnalyzer(models: models), c, name) }
            last = c
        }
        throw VisionError.modelOutput("self-check \(last.map { "\($0.instance), \($0.semantics), \($0.maskArea)" } ?? "")")
    }
}
