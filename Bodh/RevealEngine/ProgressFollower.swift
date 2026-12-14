import SwiftUI

/// Glides a value toward its target each display frame, so gesture-driven playback looks smooth.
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
