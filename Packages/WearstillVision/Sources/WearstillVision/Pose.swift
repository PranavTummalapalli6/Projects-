import CoreGraphics
import Foundation
import Vision

public enum Joint: String, CaseIterable, Codable, Sendable {
    case nose, neck, shoulderA, shoulderB, elbowA, elbowB, wristA, wristB, hipA, hipB, kneeA, kneeB, ankleA, ankleB
}

/// Body landmarks in pixels, top-left origin. Side A is always the side on the image's left, so
/// front views, back views and mirror selfies are all handled the same way.
public struct Pose: Sendable {
    public var points: [Joint: CGPoint]
    public var confidence: [Joint: Float]

    public init(points: [Joint: CGPoint], confidence: [Joint: Float] = [:]) { self.points = points; self.confidence = confidence }
    public subscript(_ j: Joint) -> CGPoint? { points[j] }

    public var hasTorso: Bool { [.shoulderA, .shoulderB, .hipA, .hipB].allSatisfy { points[$0] != nil } }
    public var hasLegs: Bool { hasHips && (points[.kneeA] != nil || points[.kneeB] != nil) }
    public var hasHips: Bool { points[.hipA] != nil && points[.hipB] != nil }
    public var isFullBody: Bool { hasTorso && points[.ankleA] != nil && points[.ankleB] != nil && points[.nose] != nil }

    var torsoLength: CGFloat? {
        guard hasTorso else { return nil }
        return mid(points[.shoulderA]!, points[.shoulderB]!).distance(to: mid(points[.hipA]!, points[.hipB]!))
    }

    /// Shoulder width over torso length: about 0.7 to 0.9 facing the camera, small when turned sideways.
    public var frontality: CGFloat? {
        guard let t = torsoLength, t > 1 else { return nil }
        return points[.shoulderA]!.distance(to: points[.shoulderB]!) / t
    }

    func mapped(_ f: (CGPoint) -> CGPoint) -> Pose { Pose(points: points.mapValues(f), confidence: confidence) }
}

func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { lerp(a, b, 0.5) }
func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
extension CGPoint {
    func distance(to o: CGPoint) -> CGFloat { hypot(x - o.x, y - o.y) }
}

public enum PersonAnalyzer {
    static let map: [(VNHumanBodyPoseObservation.JointName, String)] = [
        (.leftShoulder, "shoulderL"), (.rightShoulder, "shoulderR"), (.leftElbow, "elbowL"), (.rightElbow, "elbowR"),
        (.leftWrist, "wristL"), (.rightWrist, "wristR"), (.leftHip, "hipL"), (.rightHip, "hipR"),
        (.leftKnee, "kneeL"), (.rightKnee, "kneeR"), (.leftAnkle, "ankleL"), (.rightAnkle, "ankleR"),
        (.nose, "nose"), (.neck, "neck")]

    public static func pose(from o: VNHumanBodyPoseObservation, size: CGSize, minConfidence: Float = 0.25) -> Pose {
        var raw: [String: (CGPoint, Float)] = [:]
        for (name, key) in map {
            guard let p = try? o.recognizedPoint(name), p.confidence >= minConfidence else { continue }
            raw[key] = (CGPoint(x: p.x * size.width, y: (1 - p.y) * size.height), p.confidence)
        }
        // Which anatomical side is on the image's left? Torso decides; limbs follow it.
        var vote: CGFloat = 0
        for pair in ["shoulder", "hip"] { if let l = raw[pair + "L"], let r = raw[pair + "R"] { vote += r.0.x - l.0.x } }
        let a = vote <= 0 ? "R" : "L", b = vote <= 0 ? "L" : "R"
        var pose = Pose(points: [:])
        for part in ["shoulder", "elbow", "wrist", "hip", "knee", "ankle"] {
            for (side, s) in [(a, "A"), (b, "B")] {
                if let p = raw[part + side], let j = Joint(rawValue: part + s) { pose.points[j] = p.0; pose.confidence[j] = p.1 }
            }
        }
        for j in [Joint.nose, .neck] { if let p = raw[j.rawValue] { pose.points[j] = p.0; pose.confidence[j] = p.1 } }
        return pose
    }

    /// The person the photo is about: large, central and with a confident torso.
    static func primary(_ all: [VNHumanBodyPoseObservation], size: CGSize) -> Pose? {
        all.map { pose(from: $0, size: size) }.max { score($0, size) < score($1, size) }
            .flatMap { $0.points.count >= 4 ? $0 : nil }
    }

    private static func score(_ p: Pose, _ size: CGSize) -> CGFloat {
        let xs = p.points.values.map(\.x), ys = p.points.values.map(\.y)
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return 0 }
        let extent = hypot(x1 - x0, y1 - y0) / size.height
        let off = abs((x0 + x1) / 2 / size.width - 0.5)
        return extent * (1 - 0.8 * off) * (p.hasTorso ? 1 : 0.5)
    }

    static func analyze(_ image: CGImage) throws -> (Pose, Plane) {
        let poseRequest = VNDetectHumanBodyPoseRequest()
        let maskRequest = VNGeneratePersonSegmentationRequest()
        maskRequest.qualityLevel = .accurate
        maskRequest.outputPixelFormat = kCVPixelFormatType_OneComponent8
        #if targetEnvironment(simulator)
        for r in [poseRequest, maskRequest] as [VNImageBasedRequest] {
            if let cpu = MLComputeDeviceCPU.first { for stage in [VNComputeStage.main, .postProcessing] { r.setComputeDevice(cpu, for: stage) } }
        }
        #endif
        try VNImageRequestHandler(cgImage: image).perform([poseRequest, maskRequest])
        let size = CGSize(width: image.width, height: image.height)
        guard let pose = primary(poseRequest.results ?? [], size: size) else { throw VisionError.noPerson }
        guard let buffer = maskRequest.results?.first?.pixelBuffer else { throw VisionError.noPerson }
        CVPixelBufferLockBaseAddress(buffer, .readOnly); defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer), stride = CVPixelBufferGetBytesPerRow(buffer)
        let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
        var mask = Plane(width: w, height: h)
        for y in 0..<h { for x in 0..<w { mask.v[y * w + x] = Float(base[y * stride + x]) / 255 } }
        return (pose, mask)
    }
}

#if targetEnvironment(simulator)
import CoreML
enum MLComputeDeviceCPU {
    static var first: MLComputeDevice? { MLComputeDevice.allComputeDevices.first { if case .cpu = $0 { true } else { false } } }
}
#endif
