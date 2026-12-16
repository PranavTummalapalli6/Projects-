// Re-encodes a reveal clip for the app: HEVC, a keyframe every 6 frames so the gesture can scrub
// smoothly to any frame, no frame reordering. The clip's sound is copied through unchanged
// (14 Dec 2026: the reveals play their own sound); pass --no-audio to drop it.
//   swift Scripts/ProcessVideo/encode_reveal.swift <in.mp4> <out.mp4> [bitrate_bps] [keyframe_interval] [--no-audio]
import AVFoundation

let args = CommandLine.arguments.filter { $0 != "--no-audio" }
let keepAudio = !CommandLine.arguments.contains("--no-audio")
let inURL = URL(fileURLWithPath: args[1]), outURL = URL(fileURLWithPath: args[2])
let bitrate = args.count > 3 ? Int(args[3])! : 6_000_000
let keyInterval = args.count > 4 ? Int(args[4])! : 6   // a keyframe every 0.2 s: cheap seeks, good quality
try? FileManager.default.removeItem(at: outURL)

/// Feeds one reader output into one writer input on its own queue.
final class Pump: @unchecked Sendable {
    let output: AVAssetReaderOutput, input: AVAssetWriterInput
    var count = 0
    init(_ o: AVAssetReaderOutput, _ i: AVAssetWriterInput) { output = o; input = i }
    func run(_ group: DispatchGroup, label: String) {
        group.enter()
        let q = DispatchQueue(label: label)
        input.requestMediaDataWhenReady(on: q) {
            while self.input.isReadyForMoreMediaData {
                guard let sb = self.output.copyNextSampleBuffer() else {
                    self.input.markAsFinished(); group.leave(); return
                }
                if self.input.append(sb) { self.count += 1 }
            }
        }
    }
}

let sem = DispatchSemaphore(value: 0)
Task {
    do {
        let asset = AVURLAsset(url: inURL)
        let track = try await asset.loadTracks(withMediaType: .video)[0]
        let size = try await track.load(.naturalSize)
        let fps = try await track.load(.nominalFrameRate)
        let reader = try AVAssetReader(asset: asset)
        let rOut = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        reader.add(rOut)
        let writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
        let wIn = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: bitrate,
                AVVideoMaxKeyFrameIntervalKey: keyInterval,
                AVVideoAllowFrameReorderingKey: false,
                AVVideoExpectedSourceFrameRateKey: Int(fps.rounded()),
            ],
        ])
        wIn.expectsMediaDataInRealTime = false
        writer.add(wIn)
        var pumps = [Pump(rOut, wIn)]
        if keepAudio, let audio = try await asset.loadTracks(withMediaType: .audio).first {
            let aOut = AVAssetReaderTrackOutput(track: audio, outputSettings: nil)   // compressed AAC, copied as is
            reader.add(aOut)
            let hint = try await audio.load(.formatDescriptions).first
            let aIn = AVAssetWriterInput(mediaType: .audio, outputSettings: nil, sourceFormatHint: hint)
            aIn.expectsMediaDataInRealTime = false
            writer.add(aIn)
            pumps.append(Pump(aOut, aIn))
        }
        reader.startReading(); writer.startWriting(); writer.startSession(atSourceTime: .zero)
        let group = DispatchGroup()
        for (i, p) in pumps.enumerated() { p.run(group, label: "pump\(i)") }
        group.wait()
        await writer.finishWriting()
        let bytes = (try FileManager.default.attributesOfItem(atPath: outURL.path)[.size] as? Int) ?? 0
        print("video frames \(pumps[0].count) audio buffers \(pumps.count > 1 ? pumps[1].count : 0) status \(writer.status.rawValue) \(writer.error?.localizedDescription ?? "ok") size \(bytes / 1024) KB")
    } catch { print("error \(error)") }
    sem.signal()
}
sem.wait()
