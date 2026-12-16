import SwiftUI
import BodhKit
import RiveRuntime

/// Loads and drives one bundled Rive reveal through the `RevealContract` view model.
///
/// It only renders: completion is decided and saved by `RevealStateMachine` before any
/// animation plays, so a Rive failure, a missing file or backgrounding can never lose or
/// duplicate a completion. Any load failure leaves `rive == nil` and the stage keeps the
/// procedural Canvas scene. Only the current reveal is loaded; `unload()` frees it.
@MainActor
final class RiveRevealController: ObservableObject {
    enum LoadState: Equatable {
        case idle, loading, ready
        case unavailable(String)   // registry says no, or no bundled file: fall back silently
        case failed(String)        // file present but did not load: fall back and log
    }

    @Published private(set) var state: LoadState = .idle
    @Published private(set) var rive: RiveRuntime.Rive?
    /// Set when the file reports `revealCompleted` (optional; never required).
    @Published private(set) var fileReportedCompletion = false

    private var worker: Worker?
    private var instance: ViewModelInstance?
    private var observeTask: Task<Void, Never>?
    private(set) var revealSent = false

    let bundle: Bundle
    init(bundle: Bundle = .main) { self.bundle = bundle }

    static var allowUnapprovedPreview: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["BODH_RIVE_PREVIEW"] == "1"
        #else
        false
        #endif
    }

    func resourceExists(for kind: RevealKind) -> Bool {
        bundle.url(forResource: RevealAnimationRegistry.resourceName(for: kind), withExtension: "riv") != nil
    }

    /// Loads the reveal if the registry allows it. Safe to call repeatedly.
    func load(_ kind: RevealKind, reducedMotion: Bool, force: Bool = false) async {
        guard state == .idle else { return }
        let exists = resourceExists(for: kind)
        guard force || RevealAnimationRegistry.shouldUseRive(for: kind, resourceExists: exists,
                                                            allowUnapprovedPreview: Self.allowUnapprovedPreview) else {
            state = .unavailable(exists ? "not approved for production" : "no bundled .riv")
            return
        }
        guard exists else { state = .unavailable("no bundled .riv"); return }
        state = .loading
        let entry = RevealAnimationRegistry.entry(for: kind)
        do {
            let worker = try await Worker()
            let file = try await RiveRuntime.File(source: .local(entry.riveResource, bundle), worker: worker)
            let names = try await file.getArtboardNames()
            let artboard = try await file.createArtboard(names.contains(entry.artboard) ? entry.artboard : nil)
            let vmi = try await file.createViewModelInstance(.viewModelDefault(from: .artboardDefault(artboard)))
            let machines = try await artboard.getStateMachineNames()
            let sm = try await artboard.createStateMachine(machines.contains(RevealContract.stateMachine) ? RevealContract.stateMachine : nil,
                                                           binding: vmi)
            let rive = try await RiveRuntime.Rive(file: file, artboard: artboard, stateMachine: sm,
                                                  fit: .cover(alignment: .center))
            guard state == .loading else { return }   // unloaded while loading
            self.worker = worker
            self.instance = vmi
            self.rive = rive
            set(RevealContract.reducedMotion, reducedMotion)
            observeCompletion(vmi)
            state = .ready
        } catch {
            state = .failed(String(describing: error))
            RiveLog.warning(tag: .rive, "Bodh reveal \(kind.rawValue) fell back to Canvas: \(error)")
        }
    }

    /// Sets where the swipe has reached. The scene follows smoothly (a ~0.08 s glide on the
    /// display's refresh), so uneven touch events never make the artwork step or jitter.
    func setProgress(_ p: Double) {
        follower.target = RevealContract.blendValue(forProgress: p)
        follower.start()
    }

    private lazy var follower = ProgressFollower { [weak self] value in
        self?.instance?.setValue(of: NumberProperty(path: RevealContract.interactionProgress), to: value)
    }

    func setTilt(dx: Double, dy: Double) {
        func c(_ v: Double) -> Float { v.isFinite ? Float(min(1, max(-1, v))) : 0 }
        instance?.setValue(of: NumberProperty(path: RevealContract.tiltX), to: c(dx))
        instance?.setValue(of: NumberProperty(path: RevealContract.tiltY), to: c(dy))
    }

    func setReducedMotion(_ on: Bool) { set(RevealContract.reducedMotion, on) }

    /// Sends the reveal once; repeated calls do nothing.
    func requestReveal() {
        guard !revealSent else { return }
        revealSent = true
        setProgress(1)
        set(RevealContract.revealRequested, true)
    }

    /// Replay: back to the start pose with the same file.
    func reset() {
        revealSent = false
        fileReportedCompletion = false
        set(RevealContract.revealRequested, false)
        follower.jump(to: 0)
    }

    func unload() {
        follower.stop()
        observeTask?.cancel(); observeTask = nil
        rive = nil; instance = nil; worker = nil
        revealSent = false
        state = .idle
    }

    private func set(_ path: String, _ value: Bool) {
        instance?.setValue(of: BoolProperty(path: path), to: value)
    }

    private func observeCompletion(_ vmi: ViewModelInstance) {
        observeTask?.cancel()
        observeTask = Task { [weak self] in
            do {
                for try await done in vmi.valueStream(of: BoolProperty(path: RevealContract.revealCompleted)) {
                    if done { self?.fileReportedCompletion = true }
                }
            } catch {
                // A file without the optional output is fine.
            }
        }
    }
}

/// Eases a value toward its target once per screen refresh, then stops (no idle cost).
@MainActor
final class ProgressFollower {
    var target: Float = 0
    private(set) var shown: Float = 0
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private let apply: (Float) -> Void
    private let timeConstant = 0.08

    init(apply: @escaping (Float) -> Void) { self.apply = apply }

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: Proxy(self), selector: #selector(Proxy.tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
        last = 0
    }

    func stop() { link?.invalidate(); link = nil }

    func jump(to value: Float) { stop(); target = value; shown = value; apply(value) }

    fileprivate func tick(_ link: CADisplayLink) {
        let dt = last == 0 ? link.duration : link.timestamp - last
        last = link.timestamp
        let k = Float(1 - exp(-max(0, dt) / timeConstant))
        shown += (target - shown) * k
        if abs(target - shown) < 0.05 { shown = target; stop() }
        apply(shown)
    }

    private final class Proxy: NSObject {
        weak var owner: ProgressFollower?
        init(_ owner: ProgressFollower) { self.owner = owner }
        @objc func tick(_ link: CADisplayLink) {
            MainActor.assumeIsolated { owner?.tick(link) ?? link.invalidate() }
        }
    }
}

/// The Rive canvas. Touches go to the SwiftUI gesture layer above it, not to Rive.
struct RiveRevealCanvas: View {
    let rive: RiveRuntime.Rive
    var paused: Bool
    var body: some View {
        RiveUIViewRepresentable(rive: rive)
            .paused(paused)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
