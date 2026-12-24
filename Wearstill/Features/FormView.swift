import SwiftUI
import WearstillVision

/// The Form in its gallery. Tap cloth to select it; VoiceOver gets one element per piece.
struct FormView: View {
    let render: FormRender
    var labels: [UUID: String] = [:]
    var selected: UUID?
    var onSelect: (UUID) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dressed = false

    var body: some View {
        GeometryReader { geo in
            let k = min(geo.size.width / CGFloat(Mannequin.width), geo.size.height / CGFloat(Mannequin.height))
            let size = CGSize(width: CGFloat(Mannequin.width) * k, height: CGFloat(Mannequin.height) * k)
            ZStack {
                Ellipse().fill(.black.opacity(0.16)).frame(width: size.width * 0.42, height: size.height * 0.022).blur(radius: 7).offset(y: size.height * 0.465)
                Image(decorative: render.mannequin, scale: 1).resizable()
                ForEach(render.pieces) { p in
                    Image(decorative: p.image, scale: 1).resizable()
                        .opacity(dressed ? (selected == nil || selected == p.id ? 1 : 0.35) : 0)
                        .animation(reduceMotion ? nil : Brand.reveal.delay(dressed && selected == nil ? Double(p.slot.layer) * 0.12 : 0), value: dressed)
                        .animation(reduceMotion ? nil : Brand.reveal, value: selected)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(.rect)
            .onTapGesture { p in if let hit = render.piece(at: CGPoint(x: p.x / k, y: p.y / k)) { onSelect(hit.id) } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(render.pieces.isEmpty ? "The Form, not dressed yet" : "The Form")
            .accessibilityChildren {
                ForEach(render.pieces.reversed()) { p in Button(labels[p.id] ?? p.slot.title) { onSelect(p.id) } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { dressed = true }
    }
}

struct GalleryBackdrop: View {
    var body: some View {
        LinearGradient(stops: [.init(color: Brand.background, location: 0), .init(color: Brand.background, location: 0.8), .init(color: Brand.gallery, location: 0.93), .init(color: Brand.gallery, location: 1)], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

/// A garment cut-out on the wall.
struct CutoutView: View {
    let image: CGImage?
    var body: some View {
        ZStack {
            Brand.surface
            if let image { Image(decorative: image, scale: 1).resizable().scaledToFit().padding(12) }
        }
        .clipShape(.rect(cornerRadius: Brand.radius))
    }
}

struct GarmentCover: View {
    @Environment(Studio.self) private var studio
    let garment: Garment
    @State private var image: CGImage?
    var body: some View { CutoutView(image: image).task(id: garment.coverID) { image = await studio.cover(garment) } }
}

/// Used when a photo can't dress The Form: the real pieces, laid out as photographed and said to be so.
struct FlatLay: View {
    struct Item: Identifiable { let id: UUID; let name: String; let image: CGImage }
    let items: [Item]
    var onSelect: (UUID) -> Void = { _ in }
    var body: some View {
        VStack(spacing: Brand.Space.m) {
            ForEach(items) { i in
                Button { onSelect(i.id) } label: { Image(decorative: i.image, scale: 1).resizable().scaledToFit().shadow(color: .black.opacity(0.18), radius: 8, y: 5).frame(maxWidth: .infinity, maxHeight: .infinity) }
                    .buttonStyle(.plain).accessibilityLabel(i.name)
            }
            Text("Shown as photographed. This photo couldn't dress The Form.").font(.footnote).foregroundStyle(Brand.secondaryText).multilineTextAlignment(.center)
        }
    }
}
