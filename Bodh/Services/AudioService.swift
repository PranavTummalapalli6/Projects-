import AVFoundation
import BodhKit

/// Optional, opt-in sound. Tones are synthesised on the device (no recorded audio, so no
/// licensing), soft and short. Uses the `.ambient` category so the ring/silent switch mutes
/// them and other audio keeps playing.
@MainActor
final class AudioService {
    private let settings: SharedSettings
    private var engine: AVAudioEngine?
    private var source: AVAudioSourceNode?
    private let synth = BellSynth()

    init(settings: SharedSettings) { self.settings = settings }

    private func ensureEngine() -> Bool {
        if engine != nil { return true }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            let e = AVAudioEngine()
            let format = e.outputNode.inputFormat(forBus: 0)
            let sr = format.sampleRate
            let synth = self.synth
            let node = AVAudioSourceNode { _, _, frameCount, abl -> OSStatus in
                let buffers = UnsafeMutableAudioBufferListPointer(abl)
                for frame in 0..<Int(frameCount) {
                    let v = synth.next(sampleRate: sr)
                    for b in buffers { b.mData?.assumingMemoryBound(to: Float.self)[frame] = v }
                }
                return noErr
            }
            e.attach(node)
            e.connect(node, to: e.mainMixerNode, format: AVAudioFormat(standardFormatWithSampleRate: sr, channels: format.channelCount))
            e.mainMixerNode.outputVolume = 0.35
            try e.start()
            engine = e; source = node
            return true
        } catch { return false }
    }

    /// A soft bell. `pitch` 0...1 maps across a pentatonic scale.
    func chime(pitch: Double = 0.5) {
        guard settings.soundEnabled, ensureEngine() else { return }
        let scale: [Double] = [261.63, 293.66, 329.63, 392.0, 440.0, 523.25, 587.33]
        synth.strike(frequency: scale[min(scale.count - 1, Int(pitch * Double(scale.count)))])
    }

    func completion() {
        guard settings.soundEnabled, ensureEngine() else { return }
        synth.strike(frequency: 392.0); synth.strike(frequency: 587.33, delay: 0.12); synth.strike(frequency: 783.99, delay: 0.24)
    }

    func stop() { engine?.stop(); engine = nil; source = nil }
}

/// Additive bell voices with exponential decay. Accessed from the audio thread.
final class BellSynth: @unchecked Sendable {
    private struct Voice { var f: Double; var phase: Double = 0; var amp: Double; var delaySamples: Int }
    private var voices: [Voice] = []
    private let lock = NSLock()

    func strike(frequency: Double, delay: Double = 0) {
        lock.lock(); voices.append(Voice(f: frequency, amp: 0.25, delaySamples: Int(delay * 44100))); lock.unlock()
    }

    func next(sampleRate: Double) -> Float {
        lock.lock(); defer { lock.unlock() }
        var s = 0.0
        for i in voices.indices {
            if voices[i].delaySamples > 0 { voices[i].delaySamples -= 1; continue }
            let p = voices[i].phase
            s += voices[i].amp * (sin(p) + 0.4 * sin(p * 2.76) + 0.2 * sin(p * 5.4))
            voices[i].phase += 2 * .pi * voices[i].f / sampleRate
            voices[i].amp *= 0.99985
        }
        voices.removeAll { $0.amp < 0.0005 && $0.delaySamples == 0 }
        return Float(s * 0.5)
    }
}
