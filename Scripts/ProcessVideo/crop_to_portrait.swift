// Crops a landscape clip that has a portrait painting in the middle (white bars on the sides,
// as Google Vids made the spotted deer, 18 Dec 2026) back to a 1080 x 1920 portrait clip,
// keeping its sound. Run encode_reveal.swift on the result.
//   swift Scripts/ProcessVideo/crop_to_portrait.swift <in.mp4> <out.mov> <crop_x> <crop_width>
import AVFoundation

let a = CommandLine.arguments
let inURL = URL(fileURLWithPath: a[1]), outURL = URL(fileURLWithPath: a[2])
let cropX = Double(a[3])!, cropW = Double(a[4])!
try? FileManager.default.removeItem(at: outURL)
let sem = DispatchSemaphore(value: 0)
Task {
    let asset = AVURLAsset(url: inURL)
    let track = try! await asset.loadTracks(withMediaType: .video)[0]
    let size = try! await track.load(.naturalSize)
    let duration = try! await asset.load(.duration)
    let render = CGSize(width: 1080, height: 1920)
    let scale = render.height / size.height
    precondition(abs(cropW * scale - render.width) < 4, "crop is not 9:16")
    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
    layer.setTransform(CGAffineTransform(translationX: -cropX, y: 0).concatenating(CGAffineTransform(scaleX: scale, y: scale)), at: .zero)
    let instruction = AVMutableVideoCompositionInstruction()
    instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
    instruction.layerInstructions = [layer]
    let comp = AVMutableVideoComposition()
    comp.renderSize = render
    comp.frameDuration = CMTime(value: 1, timescale: 30)
    comp.instructions = [instruction]
    let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHEVCHighestQuality)!
    export.videoComposition = comp
    do { try await export.export(to: outURL, as: .mov) } catch { print("export failed: \(error)"); exit(1) }
    print("wrote \(outURL.path)")
    sem.signal()
}
sem.wait()
