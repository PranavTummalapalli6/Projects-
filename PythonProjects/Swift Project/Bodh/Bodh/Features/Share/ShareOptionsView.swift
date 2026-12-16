import SwiftUI
import BodhKit

/// Share as an image card (rendered on device) or as plain text with the full citation.
struct ShareOptionsView: View {
    let quote: Quote
    var reveal: RevealKind?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @State private var format: ShareCardFormat = .story
    @State private var rendered: Image?

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Picker("Format", selection: $format) {
                    ForEach(ShareCardFormat.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                ShareCard(quote: quote, reveal: reveal, format: format)
                    .frame(width: format.previewWidth, height: format.previewWidth / format.aspect)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 8)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Share card preview: \(quote.shortText), \(quote.compactCitation)")
                Spacer()
                if let rendered {
                    ShareLink(item: rendered, subject: Text(quote.compactCitation), message: Text(quote.shareText),
                              preview: SharePreview(quote.compactCitation, image: rendered)) {
                        Label("Share image", systemImage: "photo").frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.borderedProminent).tint(BodhColor.forest)
                    .accessibilityIdentifier("share.image")
                }
                ShareLink(item: quote.shareText) {
                    Label("Share text", systemImage: "text.quote").frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent).tint(BodhColor.forest)
                .accessibilityIdentifier("share.text")
            }
            .padding()
            .navigationTitle("Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .task(id: format) { render() }
        }
        .presentationDetents([.large])
    }

    @MainActor private func render() {
        let renderer = ImageRenderer(content: ShareCard(quote: quote, reveal: reveal, format: format)
            .frame(width: format.pointSize.width, height: format.pointSize.height))
        renderer.scale = 3
        rendered = renderer.uiImage.map { Image(uiImage: $0) }
    }
}

enum ShareCardFormat: String, CaseIterable, Identifiable {
    case story, square
    var id: String { rawValue }
    var label: String { self == .story ? "Story" : "Square" }
    var aspect: CGFloat { self == .story ? 9.0 / 16.0 : 1 }
    var pointSize: CGSize { self == .story ? CGSize(width: 360, height: 640) : CGSize(width: 360, height: 360) }
    var previewWidth: CGFloat { self == .story ? 220 : 300 }
}

/// The exported card. No personal data: just the verse, its citation and the Bodh mark.
/// The quote sits in a dark box in the artwork's empty space (the same place as on the Today
/// screen), so the painting stays visible around it.
struct ShareCard: View {
    let quote: Quote
    var reveal: RevealKind?
    let format: ShareCardFormat

    var body: some View {
        GeometryReader { g in
            let size = format.pointSize
            let scale = g.size.width / size.width
            ZStack(alignment: .topLeading) {
                backdrop
                quoteBox(in: size)
                HStack(spacing: 6) {
                    LotusMark().frame(width: 18, height: 18)
                    Text("Bodh").font(.system(size: 13, weight: .semibold, design: .serif)).foregroundStyle(BodhColor.gold)
                }
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(.black.opacity(0.35)))
                .position(x: size.width / 2, y: size.height - 24)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .scaleEffect(scale, anchor: .topLeading)
        }
        .aspectRatio(format.aspect, contentMode: .fit)
        .clipped()
        // The artwork is drawn larger than the card and cropped; without this its untrimmed
        // area would still catch taps meant for the controls around the preview.
        .contentShape(Rectangle())
        .allowsHitTesting(false)
    }

    @ViewBuilder private var backdrop: some View {
        if let reveal {
            RevealBackdrop(kind: reveal, dim: RevealLayout.hasPainting(reveal) ? 0.15 : 0.35)
        } else {
            BodhColor.forest
        }
    }

    /// The artwork's empty space for this card size; centred when the art has none marked, or
    /// when the marked space is too small at this crop.
    private func area(in size: CGSize) -> CGRect {
        let centred = CGRect(x: size.width * 0.07, y: size.height * 0.12, width: size.width * 0.86, height: size.height * 0.68)
        guard let reveal else { return centred }
        let r = InArtQuoteView<EmptyView>.area(for: reveal, width: size.width, height: size.height)
        return (r.height >= size.height * 0.3 && r.width >= size.width * 0.6) ? r : centred
    }

    private func quoteBox(in size: CGSize) -> some View {
        let a = area(in: size)
        let boxW = min(size.width - 32, max(a.width - 8, size.width * 0.72))
        let maxH = min(size.height - 80, max(a.height, size.height * 0.45))
        let cx = min(max(a.midX, boxW / 2 + 16), size.width - boxW / 2 - 16)
        let cy = min(max(a.midY, maxH / 2 + 16), size.height - 56 - maxH / 2)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return VStack(spacing: 10) {
            Text("“\(quote.shortText)”")
                .font(.system(size: format == .story ? 21 : 17, weight: .regular, design: .serif))
                .foregroundStyle(BodhColor.ivory)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.55)
            Text("— \(quote.compactCitation)").font(.system(size: 12, weight: .semibold)).foregroundStyle(BodhColor.gold)
                .multilineTextAlignment(.center)
            Text("Tr. \(quote.translator)").font(.system(size: 10)).foregroundStyle(BodhColor.ivory.opacity(0.75))
        }
        .padding(.horizontal, 18).padding(.vertical, 16)
        .frame(width: boxW)
        .background(shape.fill(.black.opacity(0.48)))
        .overlay(shape.strokeBorder(BodhColor.gold.opacity(0.45), lineWidth: 1))
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: boxW, height: maxH)
        .position(x: cx, y: cy)
    }
}
