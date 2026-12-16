import UIKit
import CoreHaptics
import BodhKit

/// Restrained haptics: a light tap to start, soft ticks while progressing, one gentle bloom at the end.
@MainActor
final class HapticService {
    private let settings: SharedSettings
    private var engine: CHHapticEngine?
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private var lastTick: Double = 0

    init(settings: SharedSettings) {
        self.settings = settings
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            engine = try? CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            engine?.resetHandler = { [weak self] in try? self?.engine?.start() }
        }
    }

    private var enabled: Bool { settings.hapticsEnabled }

    func begin() { guard enabled else { return }; light.impactOccurred(intensity: 0.6); lastTick = 0 }
    func tap() { guard enabled else { return }; light.impactOccurred(intensity: 0.5) }

    /// Call with reveal progress 0...1; ticks at each quarter.
    func progress(_ p: Double) {
        guard enabled else { return }
        let step = (p * 4).rounded(.down) / 4
        if step > lastTick { lastTick = step; soft.impactOccurred(intensity: 0.35 + 0.3 * step) }
    }

    func complete() {
        guard enabled else { return }
        guard let engine else { UINotificationFeedbackGenerator().notificationOccurred(.success); return }
        do {
            let events = [
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    .init(parameterID: .hapticIntensity, value: 0.7), .init(parameterID: .hapticSharpness, value: 0.3)], relativeTime: 0),
                CHHapticEvent(eventType: .hapticContinuous, parameters: [
                    .init(parameterID: .hapticIntensity, value: 0.35), .init(parameterID: .hapticSharpness, value: 0.1)],
                              relativeTime: 0.05, duration: 0.45),
            ]
            let curve = CHHapticParameterCurve(parameterID: .hapticIntensityControl,
                                               controlPoints: [.init(relativeTime: 0.05, value: 1), .init(relativeTime: 0.5, value: 0)], relativeTime: 0)
            let pattern = try CHHapticPattern(events: events, parameterCurves: [curve])
            try engine.start()
            try engine.makePlayer(with: pattern).start(atTime: 0)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}
