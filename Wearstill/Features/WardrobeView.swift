import SwiftUI
import WearstillVision

struct WardrobeView: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Brand.Space.m)], spacing: Brand.Space.l) {
                ForEach(studio.wardrobe.garments.sorted { studio.wardrobe.wearCount($0.id) > studio.wardrobe.wearCount($1.id) }) { g in
                    NavigationLink(value: g.id) {
                        VStack(alignment: .leading, spacing: 4) {
                            GarmentCover(garment: g).frame(height: 190)
                            Text(g.name).font(.subheadline.weight(.medium)).lineLimit(2)
                            Text(wears(studio.wardrobe.wearCount(g.id))).font(.caption).foregroundStyle(Brand.secondaryText)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(Brand.Space.l)
        }
        .overlay { if studio.wardrobe.garments.isEmpty { ContentUnavailableView("Nothing here yet", systemImage: "tshirt", description: Text("Your clothes appear as you photograph your outfits.")) } }
        .background(Brand.background).navigationTitle(BrandText.wardrobe)
    }
}

func wears(_ n: Int) -> String { n == 1 ? "1 wear" : "\(n) wears" }

struct GarmentView: View {
    @Environment(Studio.self) private var studio
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var renaming = false
    @State private var name = ""
    @State private var merging = false

    var body: some View {
        if let g = studio.wardrobe.garment(id) {
            let outfits = studio.wardrobe.outfits(with: id)
            ScrollView {
                VStack(alignment: .leading, spacing: Brand.Space.l) {
                    GarmentCover(garment: g).frame(height: 340)
                    HStack(alignment: .firstTextBaseline, spacing: Brand.Space.s) {
                        Text("\(studio.wardrobe.wearCount(id))").font(.numeral)
                        Text(studio.wardrobe.wearCount(id) == 1 ? "recorded wear" : "recorded wears").foregroundStyle(Brand.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    ForEach(outfits) { o in AppearanceRow(garment: g, outfit: o, isOnly: outfits.count == 1) }
                }
                .padding(Brand.Space.l)
            }
            .background(Brand.background).foregroundStyle(Brand.text)
            .navigationTitle(g.name).navigationBarTitleDisplayMode(.inline).toolbarBackground(Brand.background, for: .navigationBar)
            .toolbar {
                Menu("Edit", systemImage: "ellipsis") {
                    Button("Rename", systemImage: "pencil") { name = g.name; renaming = true }
                    Button("Same as another piece", systemImage: "arrow.triangle.merge") { merging = true }
                }
            }
            .alert("Rename", isPresented: $renaming) {
                TextField("Name", text: $name)
                Button("Save") { studio.edit { $0.update(id, name: name, category: g.category) } }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $merging) {
                GarmentPicker(title: "Which piece is it?", family: g.slot.family, excluding: id) { other in if let other { dismiss(); studio.edit { $0.merge(id, into: other) } } }
            }
        } else { ContentUnavailableView("This piece was removed", systemImage: "tshirt") }
    }
}

/// One day this garment was worn, with the way to fix a wrong match.
private struct AppearanceRow: View {
    @Environment(Studio.self) private var studio
    let garment: Garment
    let outfit: Outfit
    let isOnly: Bool
    @State private var image: CGImage?
    @State private var moving = false
    @State private var deleting = false

    var body: some View {
        if let piece = outfit.pieces.first(where: { $0.garmentID == garment.id }) {
            HStack(spacing: Brand.Space.m) {
                CutoutView(image: image).frame(width: 60, height: 74).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(outfit.capturedAt.formatted(date: .long, time: .omitted))
                    if piece.decision == .automatic { Text("Matched automatically").font(.caption).foregroundStyle(Brand.secondaryText) }
                }
                Spacer()
                Menu {
                    if piece.decision == .automatic { Button("Yes, this is right", systemImage: "checkmark") { studio.edit { $0.confirm(piece: piece.id, in: outfit.id) } } }
                    Button("It's another piece", systemImage: "arrow.left.arrow.right") { moving = true }
                    if !isOnly { Button("It's a new piece", systemImage: "plus") { studio.edit { $0.reassign(piece: piece.id, in: outfit.id, to: nil) } } }
                    Button("Delete this outfit", systemImage: "trash", role: .destructive) { deleting = true }
                } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(.rect) }
                .accessibilityLabel("Correct this wear")
            }
            .task(id: piece.id) { image = await studio.library.cutout(piece.id, outfit: outfit.id) }
            .sheet(isPresented: $moving) { GarmentPicker(title: "Which piece is it?", family: garment.slot.family, excluding: garment.id) { t in if let t { studio.edit { $0.reassign(piece: piece.id, in: outfit.id, to: t) } } } }
            .confirmationDialog("Delete this outfit and its photo?", isPresented: $deleting, titleVisibility: .visible) { Button("Delete outfit", role: .destructive) { studio.edit { $0.deleteOutfit(outfit.id) } } }
        }
    }
}
