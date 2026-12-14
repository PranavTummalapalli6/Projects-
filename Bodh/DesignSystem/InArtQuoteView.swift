import SwiftUI
import BodhKit

/// The glass quote box placed in the empty space of the reveal's artwork (the video's last frame),
/// with its actions inside the box. Reveals without a clip use a centred area.
///
/// The box is never shrunk to fit: if it is taller than the empty space it grows over the
/// artwork, staying inside the safe area, and scrolls when even the screen is too short.
struct InArtQuoteView<Footer: View>: View {
    let quote: Quote
    let kind: RevealKind
    var eyebrow: String? = nil
    @ViewBuilder var footer: () -> Footer

    @State private var boxHeight: CGFloat = 0

    var body: some View {
        // Read inside the safe area (so the insets are known), lay out over the full screen.
        GeometryReader { geo in
            let inset = geo.safeAreaInsets
            let w = geo.size.width + inset.leading + inset.trailing
            let h = geo.size.height + inset.top + inset.bottom
            let area = Self.area(for: kind, width: w, height: h)
            let margin: CGFloat = 16
            let boxW = min(w - 2 * margin, max(min(340, w - 2 * margin), area.width - 8))
            let x = min(max(area.midX - boxW / 2, margin), w - margin - boxW)
            let top = inset.top + 8, bottom = h - inset.bottom - 8
            let y = min(max(area.midY - boxHeight / 2, top), max(top, bottom - boxHeight))

            ScrollView {
                box
                    .frame(width: boxW)
                    .background(GeometryReader { g in Color.clear.preference(key: BoxHeightKey.self, value: g.size.height) })
                    .padding(.leading, x)
                    .padding(.top, y)
                    .padding(.bottom, inset.bottom + 8)
                    .frame(width: w, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .modifier(NoScrollEdgeBlur())
            .onPreferenceChange(BoxHeightKey.self) { boxHeight = $0 }
            .frame(width: w, height: h)
            .ignoresSafeArea()
        }
    }

    /// The empty space in points: the painting's quote area (clip or still), or a centred area for drawn reveals.
    static func area(for kind: RevealKind, width w: CGFloat, height h: CGFloat) -> CGRect {
        if let r = RevealLayout.quoteRect(for: kind, width: Double(w), height: Double(h)), r.width > 0, r.height > 0 {
            return CGRect(x: r.x, y: r.y, width: r.width, height: r.height)
        }
        return CGRect(x: w * 0.05, y: h * 0.15, width: w * 0.9, height: h * 0.7)
    }

    private var box: some View {
        VStack(spacing: 14) {
            if let eyebrow {
                Text(eyebrow.uppercased())
                    .font(.caption2.weight(.semibold)).tracking(1.5)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .foregroundStyle(BodhColor.gold)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(quote.quoteClassification.isVerbatim ? "“\(quote.shortText)”" : quote.shortText)
                .font(.bodhQuote(quote.shortText.count > 140 ? .body : .title3))
                .multilineTextAlignment(.center)
                .foregroundStyle(BodhColor.ivory)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("quote.text")
            if !quote.quoteClassification.isVerbatim {
                Text(quote.quoteClassification.label).font(.caption.italic()).foregroundStyle(BodhColor.gold)
            }
            VStack(spacing: 2) {
                Text(quote.compactCitation).font(.footnote.weight(.semibold)).foregroundStyle(BodhColor.gold)
                if let speaker = quote.speaker {
                    Text(quote.listener.map { "\(speaker) to \($0)" } ?? speaker)
                        .font(.footnote).foregroundStyle(BodhColor.ivory.opacity(0.85))
                }
                Text("Tr. \(quote.translator)").font(.caption).foregroundStyle(BodhColor.ivory.opacity(0.75))
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("quote.citation")
            footer()
        }
        .padding(.horizontal, 22).padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        // A soft shadow under the light text keeps it readable over brighter parts of the art.
        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
        .background(GlassBoxBackground())
        .accessibilityElement(children: .contain)
    }
}

/// See-through glass, so the painting stays visible behind the quote. Tinted dark enough for
/// the light text even over the pale paper paintings. With Reduce Transparency on it becomes a solid dark panel.
struct GlassBoxBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)

    var body: some View {
        Group {
            if reduceTransparency {
                shape.fill(BodhColor.ink.opacity(0.94))
            } else if #available(iOS 26.0, *) {
                shape.fill(.black.opacity(0.4)).glassEffect(.clear.tint(.black.opacity(0.4)), in: shape)
            } else {
                shape.fill(.ultraThinMaterial).overlay(shape.fill(.black.opacity(0.5)))
                    .environment(\.colorScheme, .dark)
            }
        }
        .overlay(shape.strokeBorder(BodhColor.gold.opacity(0.4), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// iOS 26 blurs content under the status bar at a scroll view's top edge; over the painting
/// that reads as a grey band (and turns the clock dark), so it is turned off here.
private struct NoScrollEdgeBlur: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) { content.scrollEdgeEffectHidden(true, for: .all) } else { content }
    }
}

private struct BoxHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// One compact action inside the quote box: an icon over a short caption, at least 44 pt tall.
struct QuoteBoxAction: View {
    let title: String
    let systemImage: String
    var accessibilityTitle: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage).font(.title3).frame(height: 28)
                Text(title).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(BodhColor.ivory)
        .accessibilityLabel(accessibilityTitle ?? title)
    }
}

/// The thin gold rule above the actions, then the actions in one row (two rows at
/// accessibility text sizes).
struct QuoteBoxActions<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 8) {
            Rectangle().fill(BodhColor.gold.opacity(0.35)).frame(height: 1).padding(.horizontal, 8)
                .accessibilityHidden(true)
            if typeSize.isAccessibilitySize {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) { content() }
            } else {
                HStack(spacing: 4) { content() }
            }
        }
    }
}
