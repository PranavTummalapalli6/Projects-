import SwiftUI
import AVFoundation
import BodhKit

/// Plays a bundled reveal clip (see `RevealVideoRegistry`): the gesture scrubs the opening
/// seconds, crossing the reveal plays the rest, and the last frame is held under the quote.
///
/// It only renders: completion is decided and saved by
/// `RevealStateMachine` first, so a missing or broken clip can never lose a completion.
///
/// Sound (when Settings > Sound is on): the clip's own sound plays once the reveal is crossed,
/// or, for a clip with a soundtrack (the flute), that bundled music from `soundtrackStart`.
/// It uses the `.ambient` session, so the silent switch mutes it and the person's music keeps
/// playing. If the screen moves on before the clip ends, the sound plays out to the end.
@MainActor
final class VideoRevealController: ObservableObject {
    @Published private(set) var player: AVPlayer?
    private(set) var spec: RevealVideoSpec?
    private(set) var revealSent = false
    private var soundtrack: AVAudioPlayer?
    private var soundOn = false

    private var seeking = false
    private var pendingTime: Double?
    private var reducedMotion = false
    private lazy var follower = ProgressFollower { [weak self] seconds in
        self?.scrub(to: Double(seconds))
    }

    let bundle: Bundle
    init(bundle: Bundle = .main) { self.bundle = bundle }

    /// Loads the clip if this reveal has one. Returns false (and stays empty) otherwise.
    @discardableResult
    func load(_ kind: RevealKind, reducedMotion: Bool, soundOn: Bool = false) -> Bool {
        guard player == nil else { return true }
        guard let spec = RevealVideoRegistry.spec(for: kind),
              let url = bundle.url(forResource: spec.resource, withExtension: "mp4") else { return false }
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        self.soundOn = soundOn && !reducedMotion
        if self.soundOn { Self.useAmbientSession() }
        // The clip's own sound, unless a soundtrack replaces it.
        player.isMuted = !self.soundOn || spec.soundtrack != nil
        if self.soundOn, let name = spec.soundtrack,
           let musicURL = bundle.url(forResource: name, withExtension: "m4a"),
           let music = try? AVAudioPlayer(contentsOf: musicURL) {
            music.prepareToPlay()
            soundtrack = music
        }
        player.allowsExternalPlayback = false
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.automaticallyWaitsToMinimizeStalling = false
        player.actionAtItemEnd = .pause
        self.spec = spec
        self.player = player
        self.reducedMotion = reducedMotion
        if reducedMotion { showLastFrame() }
        return true
    }

    /// Where the gesture has reached (0...1). The clip glides there smoothly.
    func setProgress(_ p: Double) {
        guard let spec, !revealSent, !reducedMotion else { return }
        follower.target = Float(spec.scrubTime(forProgress: p))
        follower.start()
    }

    /// Starts the rest of the clip once; repeated calls do nothing.
    func requestReveal(reducedMotion: Bool) {
        guard !revealSent, let player else { return }
        revealSent = true
        follower.stop()
        if reducedMotion || self.reducedMotion { showLastFrame(); return }
        pendingTime = nil
        player.play()
        if let music = soundtrack, let spec,
           let wait = spec.secondsUntilSoundtrack(from: player.currentTime().seconds) {
            music.play(atTime: music.deviceCurrentTime + wait)
        }
    }

    /// True while the reveal is playing with sound, so the caller can skip its own chime.
    var playsSound: Bool { soundOn && player != nil && !reducedMotion }

    func setReducedMotion(_ on: Bool) {
        reducedMotion = on
        if on { follower.stop(); showLastFrame() }
    }

    /// Seconds until the clip has settled, counted from where it is now.
    var secondsUntilSettle: Double {
        guard let spec, let player else { return 0 }
        if reducedMotion { return 0 }
        return spec.secondsUntilSettle(from: player.currentTime().seconds)
    }

    /// Resumes a reveal that was interrupted (e.g. the app went to the background).
    func resumeIfNeeded() {
        guard revealSent, !reducedMotion, let player, let item = player.currentItem else { return }
        if player.currentTime() < item.duration { player.play() }
    }

    func unload() {
        follower.stop()
        if revealSent, soundOn, let player, player.rate > 0 {
            // The quote is up but the clip is still going: let its sound finish.
            Self.playOut(player: player, music: soundtrack)
        } else {
            player?.pause()
            soundtrack?.stop()
        }
        player = nil
        soundtrack = nil
        spec = nil
        revealSent = false
    }

    // MARK: Sound

    /// Players kept alive after their screen has gone, until their clip ends.
    private static var tails: [UUID: (AVPlayer, AVAudioPlayer?)] = [:]

    private static func playOut(player: AVPlayer, music: AVAudioPlayer?) {
        let id = UUID()
        tails[id] = (player, music)
        let left = max(0, (player.currentItem?.duration.seconds ?? 0) - player.currentTime().seconds)
        let wait = left.isFinite ? min(left, 10) + 0.3 : 3
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            tails[id]?.0.pause()
            tails[id]?.1?.stop()
            tails[id] = nil
        }
    }

    private static func useAmbientSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    // MARK: Private

    private func showLastFrame() {
        guard let player else { return }
        player.pause()
        let end = player.currentItem?.asset.duration ?? .positiveInfinity
        let target = end.isNumeric ? CMTimeSubtract(end, CMTime(value: 1, timescale: 30)) : CMTime(seconds: 60, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// Exact seeks, one at a time; while one runs only the latest request is kept.
    private func scrub(to seconds: Double) {
        guard let player, !revealSent else { return }
        if seeking { pendingTime = seconds; return }
        seeking = true
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.seeking = false
                if let next = self.pendingTime {
                    self.pendingTime = nil
                    self.scrub(to: next)
                }
            }
        }
    }
}

/// Shows the clip filling the screen, cropped by the spec's alignment. Touches go to the
/// SwiftUI gesture layer above it.
struct VideoRevealCanvas: UIViewRepresentable {
    let player: AVPlayer
    let spec: RevealVideoSpec

    func makeUIView(context: Context) -> PlayerHostView {
        let v = PlayerHostView()
        v.configure(player: player, spec: spec)
        return v
    }

    func updateUIView(_ v: PlayerHostView, context: Context) {
        v.configure(player: player, spec: spec)
    }

    final class PlayerHostView: UIView {
        private let playerLayer = AVPlayerLayer()
        private var spec: RevealVideoSpec?

        override init(frame: CGRect) {
            super.init(frame: frame)
            clipsToBounds = true
            backgroundColor = .black
            playerLayer.videoGravity = .resize   // the frame below already keeps the aspect ratio
            layer.addSublayer(playerLayer)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        func configure(player: AVPlayer, spec: RevealVideoSpec) {
            if playerLayer.player !== player { playerLayer.player = player }
            self.spec = spec
            setNeedsLayout()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let spec, bounds.width > 0, bounds.height > 0 else { return }
            let vw = CGFloat(spec.pixelSize.width), vh = CGFloat(spec.pixelSize.height)
            let scale = max(bounds.width / vw, bounds.height / vh)
            let w = vw * scale, h = vh * scale
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            playerLayer.frame = CGRect(x: (bounds.width - w) * CGFloat(spec.cropAlignX),
                                       y: (bounds.height - h) / 2, width: w, height: h)
            CATransaction.commit()
        }
    }
}
