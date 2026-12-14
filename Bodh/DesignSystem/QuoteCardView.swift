import SwiftUI
import BodhKit

/// The quote, its citation and (when relevant) a paraphrase label. Text is native, scales
/// with Dynamic Type and is never shrunk to fit.
struct QuoteCardView: View {
    enum Style { case revealed, today, compact, share }
    let quote: Quote
    var reveal: RevealKind? = nil
    var style: Style = .today

    var body: some View {
        VStack(alignment: .center, spacing: style == .compact ? 8 : 16) {
            if let reveal, style != .compact {
                RevealEmblem(reveal, size: style == .share ? 44 : 34)
            }
            Text(quote.quoteClassification.isVerbatim ? "“\(quote.shortText)”" : quote.shortText)
                .font(.bodhQuote(style == .compact ? .body : .title3))
                .multilineTextAlignment(.center)
                .foregroundStyle(BodhColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("quote.text")
            if !quote.quoteClassification.isVerbatim {
                Text(quote.quoteClassification.label).font(.caption.italic()).foregroundStyle(BodhColor.maroon)
            }
            VStack(spacing: 2) {
                Text(quote.compactCitation)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BodhColor.maroon)
                if let speaker = quote.speaker, style != .compact {
                    Text(quote.listener.map { "\(speaker) to \($0)" } ?? speaker)
                        .font(.footnote).foregroundStyle(BodhColor.ink.opacity(0.7))
                }
                if style != .compact {
                    Text("Tr. \(quote.translator)").font(.caption).foregroundStyle(BodhColor.ink.opacity(0.6))
                }
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("quote.citation")
        }
        .padding(style == .compact ? 16 : 26)
        .frame(maxWidth: .infinity)
        .background(OrnamentalCardBackground(compact: style == .compact))
        .accessibilityElement(children: .contain)
    }
}

/// Ivory card with a thin gold double rule and small corner rosettes.
struct OrnamentalCardBackground: View {
    var compact = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18).fill(BodhColor.ivory)
            RoundedRectangle(cornerRadius: 14).strokeBorder(BodhColor.goldDeep.opacity(0.7), lineWidth: 1).padding(6)
            if !compact {
                RoundedRectangle(cornerRadius: 11).strokeBorder(BodhColor.goldDeep.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 4])).padding(10)
                GeometryReader { g in
                    ForEach(0..<4) { i in
                        Image(systemName: "seal.fill").font(.system(size: 9)).foregroundStyle(BodhColor.goldDeep.opacity(0.6))
                            .position(x: i % 2 == 0 ? 16 : g.size.width - 16, y: i < 2 ? 16 : g.size.height - 16)
                    }
                }
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
        .accessibilityHidden(true)
    }
}

/// A still frame of a reveal's artwork, used as the restrained backdrop after revealing.
/// Uses the approved painting (asset `Backdrop_<kind>`) when the app has one, else the drawn art.
struct RevealBackdrop: View {
    /// Dimming over a video reveal's last frame: light, so the painting stays visible around
    /// the quote box (the box itself is opaque).
    static let videoDim = 0.2

    let kind: RevealKind
    var dim: Double = 0.55
    var body: some View {
        if RevealLayout.hasPainting(kind), let painting = UIImage(named: "Backdrop_\(kind.rawValue)") {
            // The clip's last frame or the still painting, placed exactly as the reveal shows it
            // (same crop), so the quote box lands in the same empty space.
            GeometryReader { geo in
                let f = RevealLayout.frame(for: kind, width: geo.size.width, height: geo.size.height)
                    ?? RectValue(x: 0, y: 0, width: geo.size.width, height: geo.size.height)
                Image(uiImage: painting).resizable()
                    .frame(width: f.width, height: f.height)
                    .offset(x: f.x, y: f.y)
            }
            .overlay(Color.black.opacity(dim))
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
        } else if let painting = UIImage(named: "Backdrop_\(kind.rawValue)") {
            Color.clear
                .overlay(Image(uiImage: painting).resizable().scaledToFill())
                .clipped()
                .overlay(Color.black.opacity(dim))
                .ignoresSafeArea()
                .accessibilityHidden(true)
        } else {
            drawn
        }
    }

    private var drawn: some View {
        Canvas { gc, size in
            RevealArt.draw(kind, in: gc, size: size, state: ArtState(progress: 1, time: 0, revealTime: -1, tilt: .zero, touch: nil, reduceMotion: true, intensity: 1))
            gc.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(dim)))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
