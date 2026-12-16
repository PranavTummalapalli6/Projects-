import SwiftUI

/// Bodh brand palette (core hex values from the 12 Dec 2026 artwork brief).
/// Forest, gold, ivory, maroon and indigo are the core colours;
/// the rest are supporting tones for reveal artwork. Gold is an accent, used sparingly.
public enum BodhColor {
    public static let forest = Color(red: 0.094, green: 0.243, blue: 0.212)      // #183E36
    public static let forestDeep = Color(red: 0.059, green: 0.165, blue: 0.141)  // #0F2A24
    public static let gold = Color(red: 0.875, green: 0.761, blue: 0.541)        // #DFC28A
    public static let goldDeep = Color(red: 0.690, green: 0.584, blue: 0.341)    // #B09557
    public static let ivory = Color(red: 0.961, green: 0.918, blue: 0.839)       // #F5EAD6
    public static let maroon = Color(red: 0.475, green: 0.180, blue: 0.208)      // #792E35
    public static let indigo = Color(red: 0.141, green: 0.212, blue: 0.369)      // #24365E
    public static let peacock = Color(red: 0.122, green: 0.373, blue: 0.420)     // #1F5F6B
    public static let terracotta = Color(red: 0.710, green: 0.376, blue: 0.243)  // #B5603E
    public static let saffron = Color(red: 0.851, green: 0.604, blue: 0.243)     // #D99A3E
    public static let sandstone = Color(red: 0.839, green: 0.725, blue: 0.549)   // #D6B98C
    public static let charcoal = Color(red: 0.118, green: 0.118, blue: 0.125)    // #1E1E20
    public static let ink = Color(red: 0.165, green: 0.141, blue: 0.122)         // #2A241F text on ivory

    /// Medallion colours for reveal emblems, indexed by `RevealKind.paletteIndex`.
    public static let emblemFills: [Color] = [forest, maroon, indigo, peacock, terracotta, forestDeep]
}

public extension Font {
    /// Serif for quotations; scales with Dynamic Type.
    static func bodhQuote(_ style: Font.TextStyle = .title2) -> Font { .system(style, design: .serif) }
}

/// Small round medallion showing which reveal someone had (Friends list, Collection, widget):
/// a crop of that reveal's own painting around its subject (Resources/Emblems, made by
/// Scripts/ProcessArtwork/make_emblems.py), or the SF Symbol if the crop is missing.
public struct RevealEmblem: View {
    let kind: RevealKind
    let size: CGFloat
    public init(_ kind: RevealKind, size: CGFloat = 28) { self.kind = kind; self.size = size }
    public var body: some View {
        ZStack {
            if let art = kind.emblemArt {
                art.resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
            } else {
                Circle().fill(BodhColor.emblemFills[kind.paletteIndex])
                Image(systemName: kind.emblemSymbol)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(BodhColor.gold)
            }
            Circle().strokeBorder(BodhColor.gold.opacity(0.85), lineWidth: max(1, size / 18))
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel("\(kind.title) reveal")
    }
}

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public extension RevealKind {
    /// URL of the bundled badge painting for this reveal, if there is one.
    var emblemURL: URL? {
        Bundle.module.url(forResource: "emblem_\(rawValue)", withExtension: "jpg")
            ?? Bundle.module.url(forResource: "emblem_\(rawValue)", withExtension: "jpg", subdirectory: "Emblems")
    }

    /// The badge painting as a SwiftUI image, decoded once per reveal.
    var emblemArt: Image? { EmblemCache.image(for: self) }
}

private enum EmblemCache {
    nonisolated(unsafe) static var images: [RevealKind: Image] = [:]
    static let lock = NSLock()
    static func image(for kind: RevealKind) -> Image? {
        lock.lock(); defer { lock.unlock() }
        if let i = images[kind] { return i }
        guard let url = kind.emblemURL, let data = try? Data(contentsOf: url) else { return nil }
        #if canImport(UIKit)
        guard let ui = UIImage(data: data, scale: 3) else { return nil }
        let i = Image(uiImage: ui)
        #else
        guard let ns = NSImage(data: data) else { return nil }
        let i = Image(nsImage: ns)
        #endif
        images[kind] = i
        return i
    }
}
