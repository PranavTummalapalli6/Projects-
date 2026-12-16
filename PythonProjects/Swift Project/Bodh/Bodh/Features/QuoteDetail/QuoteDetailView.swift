import SwiftUI
import BodhKit

/// Optional depth: full passage, Sanskrit, context and source. Editorial notes are labelled
/// as such and kept apart from the translation.
struct QuoteDetailView: View {
    let quote: Quote
    var reveal: RevealKind? = nil
    @EnvironmentObject private var model: AppModel
    @State private var sharing = false

    var body: some View {
        List {
            Section {
                QuoteCardView(quote: quote, reveal: reveal, style: .compact)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            Section("Full passage") {
                Text(quote.fullTranslation).font(.bodhQuote(.body)).textSelection(.enabled)
                Text("\(quote.quoteClassification.label). The text above is the translator's own wording.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let skt = quote.originalSanskrit {
                Section("Sanskrit") {
                    Text(skt).font(.system(.title3, design: .serif)).textSelection(.enabled)
                        .environment(\.locale, Locale(identifier: "sa"))
                        .accessibilityLabel("Sanskrit verse")
                    Text("Sanskrit of the cited verse, transcribed by Wikisource contributors.").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let ctx = quote.context {
                Section("Context") { Text(ctx) }
            }
            Section {
                if let m = quote.editorialMeaning {
                    Text(m)
                } else {
                    Text("A short modern explanation for this passage has not been written yet.").foregroundStyle(.secondary)
                }
            } header: { Text("Meaning (editorial)") } footer: {
                Text("Editorial notes are Bodh's own reading, not part of the scripture or its translation.")
            }
            Section("Source") {
                LabeledContent("Citation", value: quote.compactCitation)
                LabeledContent("Translator", value: quote.translator)
                LabeledContent("Edition") { Text(quote.edition).multilineTextAlignment(.trailing) }
                LabeledContent("Rights", value: "Public domain")
                Link(destination: quote.sourceURL) { Label("View the source text", systemImage: "link") }
                Text(quote.fullCitation).font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(quote.compactCitation)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { model.toggleFavorite(quote.id) } label: {
                    Image(systemName: model.isFavorite(quote.id) ? "heart.fill" : "heart")
                }
                .accessibilityLabel(model.isFavorite(quote.id) ? "Remove from saved" : "Save")
                Button { sharing = true } label: { Image(systemName: "square.and.arrow.up") }.accessibilityLabel("Share")
            }
        }
        .sheet(isPresented: $sharing) { ShareOptionsView(quote: quote, reveal: reveal) }
    }
}
