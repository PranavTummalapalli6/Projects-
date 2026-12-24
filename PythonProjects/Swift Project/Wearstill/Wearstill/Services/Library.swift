import CoreGraphics
import Foundation
import WearstillVision

/// Files on this iPhone: wardrobe.json plus images per outfit. Nothing leaves the device.
actor Library {
    let root: URL
    init(root: URL = URL.applicationSupportDirectory.appending(path: "Wardrobe")) { self.root = root }

    private struct FormFile: Codable {
        struct Piece: Codable { var id: UUID; var slot: GarmentSlot; var bounds: CGRect }
        var pieces: [Piece]; var notes: [String]; var isFaithful: Bool; var style: MannequinStyle
    }

    private func folder(_ outfit: UUID) -> URL { root.appending(path: "Outfits/\(outfit.uuidString)") }
    private func write(_ data: Data, _ url: URL) throws { try data.write(to: url, options: [.atomic, .completeFileProtection]) }

    func loadWardrobe() throws -> Wardrobe {
        let url = root.appending(path: "wardrobe.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return Wardrobe() }
        return try JSONDecoder().decode(Wardrobe.self, from: Data(contentsOf: url))
    }

    func save(_ w: Wardrobe) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try write(JSONEncoder().encode(w), root.appending(path: "wardrobe.json"))
        // Photos of deleted outfits go with them.
        let keep = Set(w.outfits.map(\.id.uuidString)), outfits = root.appending(path: "Outfits")
        for name in (try? FileManager.default.contentsOfDirectory(atPath: outfits.path)) ?? [] where !keep.contains(name) {
            try? FileManager.default.removeItem(at: outfits.appending(path: name))
        }
    }

    /// The render is stored as it was made, so an old outfit never changes when the renderer improves.
    func store(_ render: FormRender, style: MannequinStyle, photo: CGImage, cutouts: [UUID: CGImage], outfit: UUID) throws {
        let dir = folder(outfit)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try write(ImageFile.encode(photo, png: false), dir.appending(path: "photo.jpg"))
        try write(ImageFile.encode(render.mannequin, png: true), dir.appending(path: "form.png"))
        for p in render.pieces { try write(ImageFile.encode(p.image, png: true), dir.appending(path: "form-\(p.id).png")) }
        for (id, image) in cutouts { try write(ImageFile.encode(image, png: true), dir.appending(path: "cutout-\(id).png")) }
        let f = FormFile(pieces: render.pieces.map { .init(id: $0.id, slot: $0.slot, bounds: $0.bounds) }, notes: render.notes, isFaithful: render.isFaithful, style: style)
        try write(JSONEncoder().encode(f), dir.appending(path: "form.json"))
    }

    private func image(_ url: URL) -> CGImage? { (try? Data(contentsOf: url)).flatMap { try? ImageFile.load($0) } }

    func render(_ outfit: UUID) -> FormRender? {
        let dir = folder(outfit)
        guard let data = try? Data(contentsOf: dir.appending(path: "form.json")), let f = try? JSONDecoder().decode(FormFile.self, from: data),
              let base = image(dir.appending(path: "form.png")) else { return nil }
        let pieces = f.pieces.compactMap { p in image(dir.appending(path: "form-\(p.id).png")).map { FormRender.Piece(id: p.id, slot: p.slot, image: $0, bounds: p.bounds) } }
        return FormRender(mannequin: base, pieces: pieces, notes: f.notes, isFaithful: f.isFaithful)
    }

    func photo(_ outfit: UUID) -> CGImage? { image(folder(outfit).appending(path: "photo.jpg")) }
    func cutout(_ piece: UUID, outfit: UUID) -> CGImage? { image(folder(outfit).appending(path: "cutout-\(piece).png")) }
}
