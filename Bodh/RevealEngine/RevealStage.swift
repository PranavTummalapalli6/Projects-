import SwiftUI
import BodhKit

/// Hosts one reveal experience: draws its artwork, maps the gesture to progress, plays
/// haptics/sound, offers an accessible "Reveal wisdom" button, then shows the quote.
struct RevealStage: View {
    enum Mode: Equatable { case daily, replay, friend(String) }

    let kind: RevealKind
    let quote: Quote
    var mode: Mode = .daily
    /// Called once, as soon as the reveal threshold is crossed (persist here).
    var onRevealed: () -> Void = {}
    /// Called when the closing animation has finished.
    var onFinished: () -> Void = {}

    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var machine = RevealStateMachine()
    /// Plays the reveal's video clip when one is bundled; otherwise the procedural Canvas
    /// scene below is drawn (the fallback for every failure).
    @StateObject private var video = VideoRevealController()
    @ObservedObject private var motion = AppModel.shared.motion

    @State private var drag = DragTracker()
    @State private var holdTask: Task<Void, Never>?
    @State private var holdStart: (started: Date, from: Double)?
    @State private var taps = 0
    @State private var touch: CGPoint?
    @State private var startedAt = Date()
    @State private var showSoundTip = false
    @AccessibilityFocusState private var quoteFocused: Bool

    private var reduceMotion: Bool { systemReduceMotion }
    private var useMotion: Bool { kind.interaction.usesDeviceMotion && model.settings.motionEnabled && !reduceMotion }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                artwork(size: geo.size)
                    .contentShape(Rectangle())
                    .gesture(gesture(size: geo.size))
                    .simultaneousGesture(pinchGesture)
                    .accessibilityHidden(true)

                // A replay waits for the same gesture as the first reveal (owner, 14 Dec 2026).
                if machine.phase != .completed && machine.phase != .revealing {
                    controls
                }
                if mode == .replay && machine.phase != .completed && machine.phase != .revealing {
                    closeReplayButton
                }
                if machine.phase == .completed {
                    revealedCard(height: geo.size.height)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.94)))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear {
            startedAt = Date()
            if useMotion { model.motion.start() }
        }
        .task(id: kind) {
            video.load(kind, reducedMotion: reduceMotion, soundOn: model.settings.soundEnabled)
            if mode != .replay && video.playsSound && !model.settings.soundTipDismissed
                && !Self.soundTipShownThisLaunch && !model.config.isUITesting {
                Self.soundTipShownThisLaunch = true
                showSoundTip = true
            }
        }
        .onChange(of: reduceMotion) { _, on in video.setReducedMotion(on) }
        .onDisappear { model.motion.stop(); holdTask?.cancel(); video.unload() }
        .onChange(of: motion.tilt) { _, t in
            guard useMotion, machine.phase == .interacting || machine.phase == .ready else { return }
            let strength = min(1, abs(t.dx) + max(0, t.dy + 0.6))
            if strength > 0.25 { apply(machine.progress + 0.012 * strength) }
        }
        .onChange(of: scenePhase) { _, p in
            // Interrupted while animating: the completion was already saved; just settle.
            if p != .active, machine.phase == .revealing { machine.finish() }
            if p == .active { video.resumeIfNeeded() }
        }
        .alert("This reveal has sound", isPresented: $showSoundTip) {
            Button("OK") {}
            Button("Don't Show Again") { model.settings.soundTipDismissed = true }
        } message: {
            Text("To hear it, turn Silent mode off: use the switch or Action button on the side of your iPhone, or Control Centre. You can turn reveal sound off in Settings.")
        }
        .accessibilityElement(children: .contain)
        // VoiceOver's escape gesture leaves a replay early.
        .accessibilityAction(.escape) { if mode == .replay { onFinished() } }
    }

    // MARK: Artwork

    @ViewBuilder
    private func artwork(size: CGSize) -> some View {
        if let player = video.player, let spec = video.spec {
            ZStack {
                VideoRevealCanvas(player: player, spec: spec)
                Color.black.opacity(machine.phase == .completed ? RevealBackdrop.videoDim : 0)
                    .animation(.easeInOut(duration: reduceMotion ? 0.2 : 0.6), value: machine.phase)
                    .allowsHitTesting(false)
            }
            .ignoresSafeArea()
        } else {
            canvasArtwork(size: size)
        }
    }

    @ViewBuilder
    private func canvasArtwork(size: CGSize) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion || machine.phase == .completed)) { tl in
            let t = reduceMotion ? 0 : tl.date.timeIntervalSince(startedAt)
            let revealT = machine.revealStart.map { tl.date.timeIntervalSince($0) } ?? -1
            let shown = machine.phase == .revealing || machine.phase == .completed
                ? min(1, machine.progress * 0.0 + 1) : machine.progress
            let state = ArtState(progress: easedProgress(shown, revealT: revealT), time: t, revealTime: revealT,
                                 tilt: motion.tilt, touch: touch, reduceMotion: reduceMotion,
                                 intensity: model.settings.reducedIntensity ? 0.5 : 1)
            Canvas(rendersAsynchronously: false) { gc, size in
                RevealArt.draw(kind, in: gc, size: size, state: state)
                if revealT >= 0 && !reduceMotion { Particles.burst(kind: kind, in: gc, size: size, t: revealT, intensity: state.intensity) }
                if machine.phase == .completed || revealT > 0.6 {
                    // A painting dims only as much as the Today screen's backdrop, so the hand-over matches.
                    let target = RevealLayout.hasPainting(kind) ? RevealBackdrop.videoDim : 0.72 * 0.55
                    let a = machine.phase == .completed ? 1 : min(1, (revealT - 0.6) * 1.8)
                    gc.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(a * target)))
                }
            }
        }
        .ignoresSafeArea()
    }

    private func easedProgress(_ p: Double, revealT: Double) -> Double {
        guard revealT >= 0 else { return p }
        if reduceMotion { return 1 }
        // Animate from the gesture's last value to 1 over ~0.9 s.
        let k = min(1, revealT / 0.9)
        let eased = 1 - pow(1 - k, 3)
        return lastGestureProgress + (1 - lastGestureProgress) * eased
    }
    @State private var lastGestureProgress: Double = 0
    /// The silent-mode sound tip shows at most once per launch, until "Don't Show Again".
    private static var soundTipShownThisLaunch = false

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 14) {
            Spacer()
            Text(kind.prompt)
                .font(.headline)
                .foregroundStyle(BodhColor.ivory)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(.black.opacity(0.35), in: Capsule())
                .opacity(machine.phase == .ready ? 1 : 0.6)
                .accessibilityAddTraits(.isStaticText)
            // Replays offer the button too (owner, 14 Dec 2026); they still never start by themselves.
            revealButton
        }
        .padding(.horizontal)
    }

    /// Leaves a replay without playing it.
    private var closeReplayButton: some View {
        VStack {
            HStack {
                Spacer()
                Button { onFinished() } label: {
                    Image(systemName: "xmark").font(.headline).foregroundStyle(BodhColor.ivory)
                        .frame(width: 44, height: 44)
                        .background(.black.opacity(0.35), in: Circle())
                }
                .accessibilityLabel("Close replay")
                .accessibilityIdentifier("reveal.closeReplay")
            }
            Spacer()
        }
        .padding(.horizontal)
    }

    private var revealButton: some View {
            HStack(spacing: 12) {
                Button {
                    revealNow()
                } label: {
                    Label("Reveal wisdom", systemImage: "sparkles").frame(minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(BodhColor.gold)
                .foregroundStyle(BodhColor.ink)
                .accessibilityIdentifier("reveal.button")
                .accessibilityHint("Shows the quote without the gesture")
            }
            .padding(.bottom, 28)
    }

    /// Native SwiftUI quote in the artwork's empty space (see `InArtQuoteView`). Today's reveal
    /// and replays hand over to the Today screen, which shows the same box with its actions, so
    /// here the box is only drawn for friends' reveals, with Done inside it.
    @ViewBuilder
    private func revealedCard(height: CGFloat) -> some View {
        if case .friend = mode {
            InArtQuoteView(quote: quote, kind: kind) {
                QuoteBoxActions {
                    QuoteBoxAction(title: "Done", systemImage: "checkmark") { onFinished() }
                        .accessibilityIdentifier("reveal.done")
                }
            }
            .accessibilityFocused($quoteFocused)
            .onAppear {
                quoteFocused = true
                UIAccessibility.post(notification: .announcement, argument: "\(quote.shortText). \(quote.compactCitation)")
            }
        }
    }

    // MARK: Gestures

    private func gesture(size: CGSize) -> some Gesture {
        let base = DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { v in
                if drag.start == nil {
                    drag.start = v.startLocation; drag.last = v.startLocation; begin()
                    // Holding starts with the touch itself (a separate long-press recogniser did not
                    // fire over the still paintings, so the gada never charged).
                    if kind.interaction == .hold { startHold() }
                }
                touch = v.location
                switch kind.interaction {
                case .hold:
                    break
                case .taps:
                    break
                default:
                    apply(drag.progress(for: kind.interaction, value: v, size: size))
                }
            }
            .onEnded { v in
                touch = nil
                if kind.interaction == .taps || (kind.interaction == .hold && hypot(v.translation.width, v.translation.height) < 10) {
                    if kind.interaction == .taps { registerTap() }
                }
                holdTask?.cancel(); holdTask = nil
                // Count the time actually held even if the hold loop could not keep up.
                if kind.interaction == .hold, let h = holdStart, !machine.didFire {
                    apply(h.from + Date().timeIntervalSince(h.started) / Self.holdSeconds)
                }
                holdStart = nil
                drag = DragTracker()
                lastGestureProgress = machine.progress
                if machine.touchEndedWillReveal { handleCrossing(machine.beginRevealIfReady()) }
            }
        return base
    }

    private var pinchGesture: some Gesture {
        MagnifyGesture().onChanged { v in
            guard kind.interaction == .pinchOut else { return }
            begin()
            apply((v.magnification - 1) / 0.9)
        }
    }

    private func begin() {
        if machine.phase == .ready { machine.touchBegan(); model.haptics.begin(); model.audio.chime(pitch: 0.2) }
    }

    /// A full hold; letting go after about 60% of it (~0.7 s) also completes the reveal.
    static let holdSeconds = 1.2

    private func startHold() {
        holdTask?.cancel()
        holdTask = Task { @MainActor in
            // Progress follows the time actually held (`holdSeconds` in all), not a count of frames, so a
            // busy device (a still painting redrawing every frame) cannot make the hold run short.
            let started = Date(), from = machine.progress
            holdStart = (started, from)
            while !Task.isCancelled && !machine.didFire {
                apply(from + Date().timeIntervalSince(started) / Self.holdSeconds)
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
        }
    }

    private func registerTap() {
        begin()
        taps += 1
        model.audio.chime(pitch: Double(taps) / Double(kind.tapCount + 1))
        apply(Double(taps) / Double(kind.tapCount))
    }

    private func apply(_ p: Double) {
        let before = machine.progress
        let crossed = machine.advance(to: p)
        lastGestureProgress = machine.progress
        video.setProgress(machine.progress)
        if machine.progress > before { model.haptics.progress(machine.progress) }
        handleCrossing(crossed)
    }

    private func handleCrossing(_ crossed: Bool) {
        guard crossed else { return }
        holdTask?.cancel()
        video.requestReveal(reducedMotion: reduceMotion)
        model.haptics.complete()
        // A clip with sound brings its own; the bell would clash with it.
        if !video.playsSound { model.audio.completion() }
        if mode == .daily { onRevealed() }
        // A clip keeps playing after the crossing: the quote waits until it has calmed.
        let delay = reduceMotion ? 0.15 : (video.player != nil ? max(1.25, video.secondsUntilSettle) : 1.25)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.6)) { machine.finish() }
            // Today's reveal and replays hand back to the Today screen, which shows the same
            // last frame with the quote box.
            if mode == .daily || mode == .replay { onFinished() }
        }
    }

    private func revealNow() {
        begin()
        lastGestureProgress = machine.progress
        handleCrossing(machine.beginReveal())
    }
}

extension RevealStateMachine {
    var touchEndedWillReveal: Bool { phase == .interacting && progress >= 0.6 && !didFire }
    func beginRevealIfReady() -> Bool { touchEndedWillReveal ? beginReveal() : false }
}

/// Accumulates gesture geometry and converts it into 0...1 progress per interaction kind.
struct DragTracker {
    var start: CGPoint?
    var last: CGPoint?
    var pathLength: CGFloat = 0
    var angle: Double = 0

    mutating func progress(for interaction: RevealInteraction, value v: DragGesture.Value, size: CGSize) -> Double {
        let dx = v.translation.width, dy = v.translation.height
        defer { last = v.location }
        if let last { pathLength += hypot(v.location.x - last.x, v.location.y - last.y) }
        switch interaction {
        case .dragUp: return Double(-dy / (size.height * 0.42))
        case .dragDown: return Double(dy / (size.height * 0.42))
        case .dragHorizontal: return Double(abs(dx) / (size.width * 0.55))
        case .dragOutward: return Double(abs(dx) / (size.width * 0.4))
        case .pinchOut, .tilt: return Double(pathLength / (size.height * 0.5))
        // One natural trace (about half the screen width before lifting) is enough.
        case .trace: return Double(pathLength / (size.width * 0.9))
        case .rotate:
            let c = CGPoint(x: size.width / 2, y: size.height * 0.45)
            if let last {
                let a0 = atan2(last.y - c.y, last.x - c.x), a1 = atan2(v.location.y - c.y, v.location.x - c.x)
                var d = Double(a1 - a0)
                if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }
                angle += abs(d)
            }
            // About two-thirds of a turn reveals (lifting past ~0.4 of a turn finishes it); a long
            // drag also counts, so one circling motion is always enough.
            return max(angle / (2 * .pi * 0.6), Double(pathLength / (size.width * 1.4)))
        case .hold, .taps: return 0
        }
    }
}
