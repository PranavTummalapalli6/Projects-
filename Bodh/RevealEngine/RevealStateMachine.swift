import SwiftUI
import BodhKit

/// Ready → Interacting → (Animating) → Revealing → Completed.
/// `fire` happens exactly once per stage instance, when the reveal threshold is crossed,
/// so the completion is saved even if the app is closed during the closing animation.
@MainActor
final class RevealStateMachine: ObservableObject {
    enum Phase: Equatable { case ready, interacting, animating, revealing, completed }

    @Published private(set) var phase: Phase = .ready
    /// Gesture-driven progress 0...1 (never decreases).
    @Published private(set) var progress: Double = 0
    /// Time the reveal animation began, for particles.
    @Published private(set) var revealStart: Date?
    private(set) var didFire = false

    static let threshold = 0.92

    func touchBegan() { if phase == .ready { phase = .interacting } }

    /// Returns true when this call crossed the reveal threshold.
    @discardableResult
    func advance(to p: Double) -> Bool {
        guard phase == .ready || phase == .interacting || phase == .animating else { return false }
        if phase == .ready { phase = .interacting }
        progress = max(progress, min(1, p))
        if progress >= Self.threshold { return beginReveal() }
        return false
    }

    /// Releasing short of the threshold eases the scene towards completion automatically
    /// once past 60 %, so nobody needs a precise or difficult gesture.
    func touchEnded() {
        guard phase == .interacting else { return }
        if progress >= 0.6 { phase = .animating; beginReveal() }
    }

    @discardableResult
    func beginReveal() -> Bool {
        guard !didFire else { return false }
        didFire = true
        progress = 1
        revealStart = Date()
        phase = .revealing
        return true
    }

    func finish() { if didFire { phase = .completed } }

    /// Replay support: start again without touching the assignment.
    func reset() { phase = .ready; progress = 0; revealStart = nil; didFire = false }
}
