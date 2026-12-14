import XCTest
import SwiftUI
import BodhKit
@testable import Bodh

/// Renders every reveal at the start, middle and end of its gesture. Fails if a frame is blank
/// or if the middle frame is identical to the start (the gesture would show no progress).
/// Set BODH_RENDER_DIR to also write the frames as PNGs for review.
@MainActor
final class RevealArtRenderTests: XCTestCase {
    private func render(_ kind: RevealKind, progress: Double, reveal: Bool = false) -> UIImage? {
        let view = Canvas { gc, size in
            RevealArt.draw(kind, in: gc, size: size,
                           state: ArtState(progress: progress, time: 1.3, revealTime: reveal ? 0.8 : -1, tilt: .zero,
                                           touch: CGPoint(x: 200, y: 400), reduceMotion: false, intensity: 1))
        }
        .frame(width: 200, height: 400)
        let r = ImageRenderer(content: view)
        r.scale = 1
        return r.uiImage
    }

    private func signature(_ img: UIImage) -> (variance: Double, bytes: [UInt8]) {
        let w = 40, h = 80
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img.cgImage!, in: CGRect(x: 0, y: 0, width: w, height: h))
        var lum: [Double] = []
        var i = 0
        while i < px.count {
            let sum: Double = Double(px[i]) + Double(px[i + 1]) + Double(px[i + 2])
            lum.append(sum / 3)
            i += 4
        }
        let mean: Double = lum.reduce(0, +) / Double(lum.count)
        var v: Double = 0
        for x in lum { v += (x - mean) * (x - mean) }
        return (v / Double(lum.count), px)
    }

    func testAllRevealsRenderAndProgress() throws {
        let dir = ProcessInfo.processInfo.environment["BODH_RENDER_DIR"].map(URL.init(fileURLWithPath:))
        for kind in RevealKind.allCases {
            let frames = [render(kind, progress: 0), render(kind, progress: 0.5), render(kind, progress: 1, reveal: true)]
            let imgs = try frames.map { try XCTUnwrap($0, "\(kind) did not render") }
            let sigs = imgs.map(signature)
            for (i, s) in sigs.enumerated() {
                XCTAssertGreaterThan(s.variance, 4, "\(kind) frame \(i) looks blank")
            }
            XCTAssertNotEqual(sigs[0].bytes, sigs[1].bytes, "\(kind) shows no change at 50% progress")
            if let dir {
                for (i, img) in imgs.enumerated() {
                    try img.pngData()?.write(to: dir.appending(path: "\(kind.rawValue)-\(i).png"))
                }
            }
        }
    }
}
