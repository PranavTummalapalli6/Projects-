import SwiftUI
import WearstillVision

/// One look before saving. Clear matches are already decided; only real doubts ask a question.
struct ReviewView: View {
    @Environment(Studio.self) private var studio
    @State var draft: Draft
    @State private var selected: UUID?
    @State private var saving = false
    @State private var changing: DetectedGarment?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Brand.Space.l) {
                    Group {
                        if draft.render.pieces.isEmpty {
                            FlatLay(items: draft.analysis.garments.sorted { $0.slot.layer > $1.slot.layer }.compactMap { g in draft.cutouts[g.id].map { .init(id: g.id, name: title(g), image: $0) } })
                        } else {
                            FormView(render: draft.render, labels: Dictionary(uniqueKeysWithValues: draft.analysis.garments.map { ($0.id, title($0)) }), selected: selected) { selected = selected == $0 ? nil : $0 }
                        }
                    }
                    .frame(height: 430)
                    ForEach(notes, id: \.self) { Label($0, systemImage: "info.circle").font(.footnote).foregroundStyle(Brand.secondaryText) }
                    ForEach(draft.analysis.garments.sorted { $0.slot.layer > $1.slot.layer }) { row($0) }
                }
                .padding(Brand.Space.l)
            }
            .background(Brand.background)
            .safeAreaInset(edge: .bottom) {
                Button(draft.unanswered.isEmpty ? "Save outfit" : "Choose \(draft.unanswered.count) more") { saving = true; Task { await studio.save(draft); saving = false } }
                    .buttonStyle(PrimaryButtonStyle()).disabled(!draft.unanswered.isEmpty || saving)
                    .padding(.horizontal, Brand.Space.l).padding(.vertical, Brand.Space.s).background(Brand.background)
            }
            .navigationTitle(BrandText.form).navigationBarTitleDisplayMode(.inline).toolbarBackground(Brand.background, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Retake") { studio.draft = nil } } }
            .sheet(item: $changing) { g in
                GarmentPicker(title: "Which piece is this?", family: g.slot.family, allowNew: true) { id in draft.choices[g.id] = id.map { .confirmed($0) } ?? .new }
            }
        }
        .foregroundStyle(Brand.text)
    }

    private var notes: [String] { draft.render.notes + draft.analysis.advice.map(\.message) }

    private func title(_ g: DetectedGarment) -> String {
        switch draft.choices[g.id] {
        case .automatic(let id, _), .confirmed(let id): studio.wardrobe.garment(id)?.name ?? g.slot.title
        default: "\(g.descriptor?.color.name ?? "") \(g.descriptor?.categories.first?.name.lowercased() ?? g.slot.title)"
        }
    }

    @ViewBuilder private func row(_ g: DetectedGarment) -> some View {
        VStack(alignment: .leading, spacing: Brand.Space.s) {
            HStack(spacing: Brand.Space.m) {
                CutoutView(image: draft.cutouts[g.id]).frame(width: 72, height: 88).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title(g)).font(.headline)
                    status(g).font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
                Spacer()
                if draft.choices[g.id] != nil, !studio.wardrobe.garments.isEmpty { Button { changing = g } label: { Text("Change").font(.subheadline).frame(minWidth: 44, minHeight: 44).contentShape(.rect) }.accessibilityLabel("Change \(title(g))") }
            }
            if draft.choices[g.id] == nil, case .uncertain(let options) = draft.outcomes[g.id] {
                Text("Is it one of these?").font(.subheadline)
                HStack(alignment: .top, spacing: Brand.Space.s) {
                    ForEach(options) { c in
                        if let known = studio.wardrobe.garment(c.garmentID) {
                            Button { draft.choices[g.id] = .confirmed(known.id) } label: { card(known.name) { GarmentCover(garment: known) } }
                        }
                    }
                    Button { draft.choices[g.id] = .new } label: { card("New piece") { ZStack { Brand.surface; Image(systemName: "plus").font(.title2) }.clipShape(.rect(cornerRadius: Brand.radius)) } }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func card(_ name: String, @ViewBuilder _ picture: () -> some View) -> some View {
        VStack(spacing: 4) { picture().frame(height: 96); Text(name).font(.caption).lineLimit(2).multilineTextAlignment(.center) }.frame(maxWidth: 110)
    }

    @ViewBuilder private func status(_ g: DetectedGarment) -> some View {
        switch draft.choices[g.id] {
        case .automatic(let id, _): Label(studio.wardrobe.wearCount(id) == 1 ? "Worn once before" : "Worn \(studio.wardrobe.wearCount(id)) times before", systemImage: "checkmark.circle")
        case .confirmed: Label("You chose this", systemImage: "checkmark.circle")
        case .new: Label("New piece", systemImage: "plus.circle")
        case nil: Label("Not sure", systemImage: "questionmark.circle")
        }
    }
}

/// Visual choice of an existing garment.
struct GarmentPicker: View {
    @Environment(Studio.self) private var studio
    @Environment(\.dismiss) private var dismiss
    let title: String
    let family: String
    var excluding: UUID?
    var allowNew = false
    let choose: (UUID?) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: Brand.Space.m)], spacing: Brand.Space.m) {
                    if allowNew { cell("New piece") { ZStack { Brand.surface; Image(systemName: "plus").font(.title2) }.clipShape(.rect(cornerRadius: Brand.radius)) } action: { choose(nil) } }
                    ForEach(studio.wardrobe.garments.filter { $0.slot.family == family && $0.id != excluding }) { g in cell(g.name) { GarmentCover(garment: g) } action: { choose(g.id) } }
                }
                .padding(Brand.Space.l)
            }
            .background(Brand.background).navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbarBackground(Brand.background, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func cell(_ name: String, @ViewBuilder _ picture: () -> some View, action: @escaping () -> Void) -> some View {
        Button { action(); dismiss() } label: { VStack(spacing: 6) { picture().frame(height: 128); Text(name).font(.caption).lineLimit(2) } }.buttonStyle(.plain)
    }
}
