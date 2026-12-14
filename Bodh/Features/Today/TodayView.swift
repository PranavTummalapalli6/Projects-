import SwiftUI
import BodhKit

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @State private var stageActive = false
    @State private var replaying = false
    @State private var showDetail = false
    @State private var sharing = false
    /// Set when today's reveal has just finished here, so the quote is announced once.
    @State private var justRevealed = false
    @AccessibilityFocusState private var quoteFocused: Bool

    var body: some View {
        NavigationStack {
            Group {
                if let quote = model.todayQuote {
                    if !model.today.isRevealed || stageActive {
                        ZStack(alignment: .top) {
                            RevealStage(kind: model.today.reveal, quote: quote, mode: .daily,
                                        onRevealed: { model.completeReveal() },
                                        onFinished: {
                                            // The reveal hands over at once: this screen shows the same
                                            // last frame, with the quote box in its empty space.
                                            justRevealed = true
                                            withAnimation(.easeInOut(duration: 0.6)) { stageActive = false }
                                        })
                            .id(model.today.dayKey)
                            header(light: true)
                        }
                        .onAppear { if !model.today.isRevealed { stageActive = true } }
                    } else {
                        revealed(quote)
                    }
                } else {
                    ContentUnavailableView("Today's quote is unavailable", systemImage: "exclamationmark.triangle",
                                           description: Text("Please update Bodh."))
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showDetail) {
                if let q = model.todayQuote { QuoteDetailView(quote: q, reveal: model.today.reveal) }
            }
        }
        .fullScreenCover(isPresented: $replaying) {
            if let q = model.todayQuote {
                // Waits for the reveal's gesture, plays, then returns here. No slide: this screen shows the same last frame.
                RevealStage(kind: model.today.reveal, quote: q, mode: .replay, onFinished: { setReplaying(false) })
                    .environmentObject(model)
            }
        }
        .sheet(isPresented: $sharing) {
            if let q = model.todayQuote { ShareOptionsView(quote: q, reveal: model.today.reveal) }
        }
    }

    private func header(light: Bool) -> some View {
        VStack(spacing: 4) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .font(.subheadline.weight(.medium))
            Text("TODAY'S WISDOM").font(.caption2.weight(.semibold)).tracking(2).opacity(0.8)
        }
        .foregroundStyle(light ? BodhColor.ivory : BodhColor.ink)
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func revealed(_ quote: Quote) -> some View {
        let kind = model.today.reveal
        let date = Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day())
        return ZStack {
            RevealBackdrop(kind: kind, dim: RevealLayout.hasPainting(kind) ? RevealBackdrop.videoDim : 0.55)
            InArtQuoteView(quote: quote, kind: kind, eyebrow: "\(date) · Today's wisdom") {
                actions(quote)
            }
            .contentShape(Rectangle())
            .accessibilityFocused($quoteFocused)
        }
        .accessibilityElement(children: .contain)
        .onAppear {
            guard justRevealed else { return }
            justRevealed = false
            quoteFocused = true
            UIAccessibility.post(notification: .announcement, argument: "\(quote.shortText). \(quote.compactCitation)")
        }
    }

    /// Opens or closes the replay without the sheet's slide animation.
    private func setReplaying(_ on: Bool) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { replaying = on }
    }

    /// Save, Share, Meaning and Replay, inside the quote box.
    private func actions(_ quote: Quote) -> some View {
        let fav = model.isFavorite(quote.id)
        return QuoteBoxActions {
            QuoteBoxAction(title: fav ? "Saved" : "Save", systemImage: fav ? "heart.fill" : "heart") {
                model.toggleFavorite(quote.id)
            }
            .accessibilityIdentifier("today.favorite")
            .accessibilityValue(fav ? "Saved" : "Not saved")
            QuoteBoxAction(title: "Share", systemImage: "square.and.arrow.up") { sharing = true }
                .accessibilityIdentifier("today.share")
            QuoteBoxAction(title: "Meaning", systemImage: "book", accessibilityTitle: "Explore the meaning") { showDetail = true }
                .accessibilityIdentifier("today.explore")
            QuoteBoxAction(title: "Replay", systemImage: "arrow.counterclockwise", accessibilityTitle: "Replay the reveal") { setReplaying(true) }
                .accessibilityIdentifier("today.replay")
        }
    }
}
