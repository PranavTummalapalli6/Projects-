import SwiftUI
import BodhKit

/// Every quote the person has received, plus favourites, searchable by text, theme, speaker or citation.
/// (The 184-theme filter menu was removed on 14 Dec 2026 at the owner's request: search covers themes.)
struct CollectionView: View {
    @EnvironmentObject private var model: AppModel
    @State private var filter: Filter = .all
    @State private var search = ""

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", favorites = "Favorites", gita = "Gita", ramayana = "Ramayana"
        var id: String { rawValue }
    }

    private struct Entry: Identifiable { let assignment: DailyAssignment; let quote: Quote; var id: String { assignment.dayKey } }

    private var entries: [Entry] {
        model.history
            .filter { $0.isRevealed || $0.dayKey < model.today.dayKey }
            .reversed()
            .compactMap { a in model.library.quote(id: a.quoteID).map { Entry(assignment: a, quote: $0) } }
            .filter { e in
                switch filter {
                case .all: true
                case .favorites: model.isFavorite(e.quote.id)
                case .gita: e.quote.scripture == .bhagavadGita
                case .ramayana: e.quote.scripture == .valmikiRamayana
                }
            }
            .filter { search.isEmpty || $0.quote.shortText.localizedCaseInsensitiveContains(search)
                || $0.quote.compactCitation.localizedCaseInsensitiveContains(search)
                || ($0.quote.speaker ?? "").localizedCaseInsensitiveContains(search)
                || $0.quote.themes.contains { $0.localizedCaseInsensitiveContains(search) } }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Show", selection: $filter) {
                        ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("collection.filter")
                }
                if entries.isEmpty {
                    ContentUnavailableView(filter == .favorites ? "No favorites yet" : "Your collection starts today",
                                           systemImage: filter == .favorites ? "heart" : "books.vertical",
                                           description: Text(filter == .favorites ? "Tap the heart on a quote to add it to your favorites." : "Each verse you reveal is kept here."))
                        .listRowBackground(Color.clear)
                }
                ForEach(entries) { e in
                    NavigationLink {
                        QuoteDetailView(quote: e.quote, reveal: e.assignment.reveal)
                    } label: {
                        row(e)
                    }
                    .swipeActions {
                        Button { model.toggleFavorite(e.quote.id) } label: {
                            Label(model.isFavorite(e.quote.id) ? "Remove from Favorites" : "Add to Favorites", systemImage: model.isFavorite(e.quote.id) ? "heart.slash" : "heart")
                        }.tint(BodhColor.maroon)
                    }
                }
            }
            .searchable(text: $search, prompt: "Search verses, themes, speakers")
            .navigationTitle("Collection")
        }
    }

    private func row(_ e: Entry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            RevealEmblem(e.assignment.reveal, size: 30)
            VStack(alignment: .leading, spacing: 4) {
                Text(e.quote.shortText).font(.bodhQuote(.body)).lineLimit(3)
                HStack {
                    Text(e.quote.compactCitation).font(.caption.weight(.semibold)).foregroundStyle(BodhColor.maroon)
                    Spacer()
                    Text(e.assignment.day.formatted(.dateTime.month(.abbreviated).day())).font(.caption).foregroundStyle(.secondary)
                }
            }
            if model.isFavorite(e.quote.id) { Image(systemName: "heart.fill").foregroundStyle(BodhColor.maroon).accessibilityLabel("Favorite") }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
