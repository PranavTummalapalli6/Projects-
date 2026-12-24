import CoreGraphics
import Foundation

/// A finished analysis as a file. Development only: Core ML is broken in simulators on Intel
/// Macs, so screens are checked there with analyses the same pipeline produced on macOS.
public struct AnalysisArchive: Codable {
    struct Piece: Codable { var id: UUID; var slot: GarmentSlot; var mask: Data; var bounds: CGRect; var score: Float; var isPartial: Bool; var descriptor: GarmentDescriptor? }
    var photo: Data, points: [Joint: CGPoint], pieces: [Piece], timings: [String: Double], advice: [CaptureAdvice]

    public init(_ a: OutfitAnalysis) {
        photo = ImageFile.encode(a.image, png: false, quality: 0.95); points = a.pose.points; timings = a.timings; advice = a.advice
        pieces = a.garments.map { g in
            var r = Raster(width: g.mask.width, height: g.mask.height)
            for i in g.mask.v.indices { let v = UInt8(g.mask.v[i] * 255); for k in 0..<3 { r.pixels[i * 4 + k] = v }; r.pixels[i * 4 + 3] = 255 }
            return Piece(id: g.id, slot: g.slot, mask: ImageFile.encode(r.cgImage, png: true), bounds: g.bounds, score: g.segmentationScore, isPartial: g.isPartial, descriptor: g.descriptor)
        }
    }

    public func analysis() throws -> OutfitAnalysis {
        let cg = try ImageFile.load(photo), raster = Raster(cg, width: cg.width, height: cg.height)
        return OutfitAnalysis(image: cg, raster: raster, pose: Pose(points: points), garments: try pieces.map { p in
            let m = try ImageFile.load(p.mask), r = Raster(m, width: raster.width, height: raster.height)
            return DetectedGarment(id: UUID(), slot: p.slot, mask: Plane(width: r.width, height: r.height, values: (0..<r.width * r.height).map { Float(r.pixels[$0 * 4]) / 255 }), bounds: p.bounds, segmentationScore: p.score, isPartial: p.isPartial, descriptor: p.descriptor)
        }, timings: timings, advice: advice)
    }
}
