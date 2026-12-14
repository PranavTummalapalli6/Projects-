import CoreMotion
import Combine

/// Device tilt for the Monsoon and River reveals. Runs only while such a reveal is on screen,
/// at a modest rate, and is never required: those reveals also respond to a drag.
@MainActor
final class MotionService: ObservableObject {
    @Published private(set) var tilt: CGVector = .zero   // gravity x/y, -1...1
    private let manager = CMMotionManager()
    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let g = m?.gravity else { return }
            self?.tilt = CGVector(dx: g.x, dy: g.y)
        }
    }

    func stop() {
        if manager.isDeviceMotionActive { manager.stopDeviceMotionUpdates() }
        tilt = .zero
    }
}
