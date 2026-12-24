import CoreGraphics
import Foundation

public struct OutfitAnalysis: Sendable {
    public let image: CGImage
    public let raster: Raster
    public let pose: Pose
    public var garments: [DetectedGarment]
    public let timings: [String: Double]
    public let advice: [CaptureAdvice]
}

public enum CaptureAdvice: String, Codable, Sendable, CaseIterable {
    case tooDark, tooBright, feetMissing, headMissing, turnedSideways, tooSmall, legsMissing
    public var message: String {
        switch self {
        case .tooDark: "It's a little dark. Face a window or a lamp."
        case .tooBright: "The light is very strong. Step out of direct sun."
        case .feetMissing: "Step back until your shoes are in view."
        case .headMissing: "Tilt up a little, or step back."
        case .turnedSideways: "Turn towards the camera."
        case .tooSmall: "Come a little closer."
        case .legsMissing: "Only your top half is visible. Step back to include the rest."
        }
    }

    public static func check(pose: Pose, size: CGSize, brightness: Float?) -> [CaptureAdvice] {
        var out: [CaptureAdvice] = []
        if let b = brightness { if b < 0.16 { out.append(.tooDark) } else if b > 0.93 { out.append(.tooBright) } }
        if pose[.nose] == nil && pose[.neck] == nil { out.append(.headMissing) }
        if !pose.hasLegs { out.append(.legsMissing) } else if pose[.ankleA] == nil && pose[.ankleB] == nil { out.append(.feetMissing) }
        if let f = pose.frontality, f < 0.38 { out.append(.turnedSideways) }
        let ys = pose.points.values.map(\.y)
        if let a = ys.min(), let b = ys.max(), (b - a) / size.height < 0.38, pose.hasLegs { out.append(.tooSmall) }
        return out
    }
}

/// Photo in, garments with descriptors out. Everything runs on this device.
public final class OutfitAnalyzer: @unchecked Sendable {
    public let models: VisionModels
    /// Longest side of the person crop that masks and cut-outs are made from.
    static let workingSide: CGFloat = 1400
    private let queue = DispatchQueue(label: "wearstill.vision", qos: .userInitiated)

    public init(models: VisionModels) { self.models = models }

    public func analyze(_ image: CGImage) async throws -> OutfitAnalysis {
        try Task.checkCancellation()
        let cancelled = CancelFlag()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { c in
                queue.async { c.resume(with: Result { try autoreleasepool { try self.run(image, cancelled) } }) }
            }
        } onCancel: { cancelled.set() }
    }

    private func run(_ source: CGImage, _ cancelled: CancelFlag) throws -> OutfitAnalysis {
        var t: [String: Double] = [:]
        func time<T>(_ k: String, _ f: () throws -> T) throws -> T {
            if cancelled.isSet { throw CancellationError() }
            let s = CFAbsoluteTimeGetCurrent(); defer { t[k, default: 0] += CFAbsoluteTimeGetCurrent() - s }
            return try f()
        }
        let (pose0, mask0) = try time("person") { try PersonAnalyzer.analyze(source) }

        // Work on the person, not the room: more pixels per garment for every later step.
        let full = CGRect(x: 0, y: 0, width: source.width, height: source.height)
        let pts = Array(pose0.points.values)
        var box = CGRect(x: pts.map(\.x).min()!, y: pts.map(\.y).min()!, width: 0, height: 0).union(CGRect(x: pts.map(\.x).max()!, y: pts.map(\.y).max()!, width: 0, height: 0))
        let unit = max(pose0.torsoLength ?? box.height / 3, box.width / 3)
        box = box.insetBy(dx: -unit * 0.75, dy: -unit * 0.55).intersection(full).integral.intersection(full)
        let scale = min(2, Self.workingSide / max(box.width, box.height))
        let w = Int(box.width * scale), h = Int(box.height * scale)
        let raster = Raster(source, rect: box, width: w, height: h)
        let cg = raster.cgImage
        let pose = pose0.mapped { CGPoint(x: ($0.x - box.minX) * scale, y: ($0.y - box.minY) * scale) }
        let person = crop(mask0, box, full, w, h)

        var garments = try time("garments") { try GarmentSegmenter(models: models).segment(image: raster, cg: cg, pose: pose, person: person) }
        let describer = GarmentDescriber(models: models)
        for i in garments.indices { garments[i].descriptor = try time("recognition") { try describer.describe(raster, garments[i]) } }

        garments.removeAll { g in g.descriptor.map { !describer.isClothing($0, slot: g.slot) } ?? true }

        let small = Raster(cg, width: 64, height: 64)
        let sceneLuma = (0..<4096).reduce(Float(0)) { $0 + Float(small.pixels[$1 * 4 + 1]) } / 4096 / 255
        let advice = CaptureAdvice.check(pose: pose0, size: full.size, brightness: sceneLuma)
        t["total"] = t.values.reduce(0, +)
        return OutfitAnalysis(image: cg, raster: raster, pose: pose, garments: garments, timings: t, advice: advice)
    }

    private func crop(_ m: Plane, _ box: CGRect, _ full: CGRect, _ w: Int, _ h: Int) -> Plane {
        var out = Plane(width: w, height: h)
        let sx = CGFloat(m.width) / full.width, sy = CGFloat(m.height) / full.height
        for y in 0..<h {
            let fy = (box.minY + (CGFloat(y) + 0.5) / CGFloat(h) * box.height) * sy - 0.5
            for x in 0..<w {
                let fx = (box.minX + (CGFloat(x) + 0.5) / CGFloat(w) * box.width) * sx - 0.5
                let x0 = max(0, min(m.width - 2, Int(fx))), y0 = max(0, min(m.height - 2, Int(fy)))
                let u = Float(max(0, min(1, fx - CGFloat(x0)))), v = Float(max(0, min(1, fy - CGFloat(y0))))
                out[x, y] = (m[x0, y0] * (1 - u) + m[x0 + 1, y0] * u) * (1 - v) + (m[x0, y0 + 1] * (1 - u) + m[x0 + 1, y0 + 1] * u) * v
            }
        }
        return out
    }
}

final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock(); private var value = false
    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}
