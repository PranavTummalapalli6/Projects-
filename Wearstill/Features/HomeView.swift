import PhotosUI
import SwiftUI
import WearstillVision

struct HomeView: View {
    @Environment(Studio.self) private var studio
    @State private var path = NavigationPath()
    @State private var showCamera = false
    @State private var picked: PhotosPickerItem?
    @State private var showPhoto = false
    @State private var photo: CGImage?
    @State private var flat: [FlatLay.Item] = []

    private enum Place: Hashable { case wardrobe, lab }

    var body: some View {
        @Bindable var studio = studio
        NavigationStack(path: $path) {
            ZStack {
                GalleryBackdrop()
                VStack(spacing: Brand.Space.s) {
                    header
                    stage.frame(maxHeight: .infinity)
                    actions
                }
                .padding(.horizontal, Brand.Space.l).padding(.bottom, Brand.Space.s)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Place.self) { switch $0 { case .wardrobe: WardrobeView(); case .lab: LabView() } }
            .navigationDestination(for: UUID.self) { GarmentView(id: $0) }
        }
        .foregroundStyle(Brand.text)
        .fullScreenCover(isPresented: $showCamera) { CaptureView { studio.process($0) } }
        .sheet(item: $studio.draft) { ReviewView(draft: $0).interactiveDismissDisabled() }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { if let d = try? await item.loadTransferable(type: Data.self) { studio.process(d, at: ImageFile.captureDate(d) ?? .now) }; picked = nil }
        }
        .onChange(of: studio.latest?.outfit.id) { showPhoto = false; photo = nil }
        .alert("That didn't work", isPresented: Binding(get: { if case .failed = studio.work { true } else { false } }, set: { if !$0 { studio.dismissError() } })) {
            Button("OK") { studio.dismissError() }
        } message: { if case .failed(let m) = studio.work { Text(m) } }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(BrandText.wordmark).font(.wordmark).tracking(-1).accessibilityLabel(BrandText.name).accessibilityAddTraits(.isHeader)
            Spacer()
            Button { path.append(Place.lab) } label: { Image(systemName: "gearshape").frame(width: 44, height: 44) }.accessibilityLabel("Test lab")
        }
    }

    @ViewBuilder private var stage: some View {
        if let latest = studio.latest {
            VStack(spacing: 4) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(BrandText.dailyEdit).font(.editorial)
                        // Never present an older outfit as today's.
                        Eyebrow(latest.outfit.day == Outfit.day(of: .now, in: .current) ? "Today" : "Last worn \(latest.outfit.capturedAt.formatted(date: .abbreviated, time: .omitted))")
                    }
                    Spacer()
                    Button(showPhoto ? BrandText.form : "Photo", systemImage: showPhoto ? "figure.stand" : "photo") { showPhoto.toggle() }.font(.subheadline).frame(minHeight: 44)
                }
                if showPhoto {
                    Group { if let photo { Image(photo, scale: 1, label: Text("Your outfit photo")).resizable().scaledToFit().clipShape(.rect(cornerRadius: Brand.radius)) } else { ProgressView() } }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .task(id: latest.outfit.id) { photo = await studio.library.photo(latest.outfit.id) }
                } else if latest.render.pieces.isEmpty {
                    FlatLay(items: flat) { open($0, latest.outfit) }
                        .task(id: latest.outfit.id) {
                            var items: [FlatLay.Item] = []
                            for p in latest.outfit.pieces.sorted(by: { $0.slot.layer > $1.slot.layer }) {
                                if let i = await studio.library.cutout(p.id, outfit: latest.outfit.id) { items.append(.init(id: p.id, name: studio.wardrobe.garment(p.garmentID)?.name ?? p.slot.title, image: i)) }
                            }
                            flat = items
                        }
                } else {
                    FormView(render: latest.render, labels: labels(latest.outfit)) { open($0, latest.outfit) }.id(latest.outfit.id)
                    if !latest.render.isFaithful { Text("Approximate: this photo's pose was hard to dress.").font(.footnote).foregroundStyle(Brand.secondaryText) }
                }
            }
        } else {
            VStack(spacing: 4) {
                FormView(render: .empty(studio.style))
                Text(BrandText.tagline).font(.editorial)
                Text("Photograph today's outfit to dress The Form.").font(.subheadline).foregroundStyle(Brand.secondaryText).multilineTextAlignment(.center)
            }
        }
    }

    private func open(_ piece: UUID, _ outfit: Outfit) { if let p = outfit.pieces.first(where: { $0.id == piece }) { path.append(p.garmentID) } }

    private func labels(_ o: Outfit) -> [UUID: String] {
        Dictionary(uniqueKeysWithValues: o.pieces.map { ($0.id, studio.wardrobe.garment($0.garmentID)?.name ?? $0.slot.title) })
    }

    @ViewBuilder private var actions: some View {
        if studio.work == .working {
            HStack { ProgressView(); Text("Picking out your clothes…"); Spacer(); Button("Cancel") { studio.cancel() } }.frame(minHeight: 52)
        } else if case .failed(let m) = studio.engine {
            Text(m).font(.footnote).foregroundStyle(Brand.warning)
        } else {
            HStack(spacing: Brand.Space.m) {
                PhotosPicker(selection: $picked, matching: .images) { icon("photo.on.rectangle") }.accessibilityLabel("Choose a photo")
                Button { showCamera = true } label: { Text(studio.engine == .loading ? "Getting ready…" : "Capture") }.buttonStyle(PrimaryButtonStyle())
                Button { path.append(Place.wardrobe) } label: { icon("tshirt") }.accessibilityLabel("The Wardrobe, \(studio.wardrobe.garments.count) pieces")
            }
            .disabled(studio.engine == .loading)
        }
    }

    private func icon(_ n: String) -> some View { Image(systemName: n).font(.title3).frame(width: 52, height: 52).background(Brand.surface, in: .rect(cornerRadius: Brand.radius)) }
}
