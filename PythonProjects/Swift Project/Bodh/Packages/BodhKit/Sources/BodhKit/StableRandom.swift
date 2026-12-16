import Foundation

/// Process-independent hashing and randomness. Never use Swift's `hashValue`
/// for anything persisted: it is seeded per process.
public enum StableHash {
    /// 64-bit FNV-1a over UTF-8 bytes.
    public static func fnv1a(_ string: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for b in string.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return h
    }
    public static func combine(_ parts: String...) -> UInt64 { fnv1a(parts.joined(separator: "\u{1F}")) }
}

/// SplitMix64: tiny, fast, well-distributed, deterministic.
public struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

public extension Array {
    /// Fisher–Yates with a deterministic generator (the standard library's
    /// `shuffled(using:)` algorithm is not documented as stable across releases).
    func stableShuffled(seed: UInt64) -> [Element] {
        var a = self
        var rng = SplitMix64(seed: seed)
        guard a.count > 1 else { return a }
        for i in stride(from: a.count - 1, to: 0, by: -1) {
            let j = Int(rng.next() % UInt64(i + 1))
            a.swapAt(i, j)
        }
        return a
    }
}
