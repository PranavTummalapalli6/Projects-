import WidgetKit
import SwiftUI
import BodhKit

/// Reads the same ledger as the app (App Group). Future days are projected, not saved, so the
/// widget never assigns a day differently from the app.
struct DailyEntry: TimelineEntry {
    let date: Date
    let assignment: DailyAssignment?
    let quote: Quote?
    let hideQuote: Bool
}

struct DailyProvider: TimelineProvider {
    private var appGroup: String? { Bundle.main.object(forInfoDictionaryKey: "BodhAppGroup") as? String }

    func placeholder(in context: Context) -> DailyEntry {
        DailyEntry(date: Date(), assignment: nil, quote: QuoteLibrary.bundled.quotes.first, hideQuote: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entries(now: Date()).first ?? placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyEntry>) -> Void) {
        let list = entries(now: Date())
        // Refresh just after the next local midnight (entries cover it), and again in 6 hours as a fallback.
        completion(Timeline(entries: list, policy: .after(Date().addingTimeInterval(6 * 3600))))
    }

    private func entries(now: Date) -> [DailyEntry] {
        let settings = SharedSettings(appGroup: appGroup)
        let ledger = LedgerStore(url: LedgerStore.defaultURL(appGroup: appGroup))
        let today = LocalDay(date: now)
        let days = ledger.projectedAssignments(from: today, count: 2, preference: settings.scripturePreference)
        let hideMode = settings.widgetSpoilerMode == .hideUntilRevealed
        return days.enumerated().map { i, a in
            let start = i == 0 ? now : a.day.startDate(in: .current)
            return DailyEntry(date: start, assignment: a, quote: QuoteLibrary.bundled.quote(id: a.quoteID),
                              hideQuote: hideMode && !a.isRevealed)
        }
    }
}

struct DailyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DailyEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryInline: inline
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            default: home
            }
        }
        .widgetURL(URL(string: "bodh://today"))
    }

    private var inline: some View {
        Text(entry.hideQuote || entry.quote == nil ? "Today's wisdom awaits" : entry.quote!.compactCitation)
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: entry.hideQuote ? "sparkles" : (entry.assignment?.reveal.emblemSymbol ?? "sparkles"))
                .font(.title3)
        }
        .accessibilityLabel(entry.hideQuote ? "Today's wisdom awaits" : "Bodh")
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let q = entry.quote, !entry.hideQuote {
                Text(q.shortText).font(.caption).lineLimit(3)
                Text(q.compactCitation).font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("Bodh").font(.headline)
                Text("Today's wisdom awaits").font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 10) {
            HStack(spacing: 6) {
                if let r = entry.assignment?.reveal, !entry.hideQuote { RevealEmblem(r, size: 20) }
                Text("BODH").font(.caption2.weight(.semibold)).tracking(2).foregroundStyle(BodhColor.gold)
                Spacer()
            }
            if let q = entry.quote, !entry.hideQuote {
                Text("“\(q.shortText)”")
                    .font(.system(family == .systemSmall ? .footnote : .body, design: .serif))
                    .foregroundStyle(BodhColor.ivory)
                    .lineLimit(family == .systemLarge ? 12 : (family == .systemSmall ? 6 : 4))
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text(q.compactCitation).font(.caption2.weight(.semibold)).foregroundStyle(BodhColor.gold)
            } else {
                Spacer(minLength: 0)
                Text("Today's wisdom awaits").font(.system(.headline, design: .serif)).foregroundStyle(BodhColor.ivory)
                Text("Tap to reveal").font(.caption).foregroundStyle(BodhColor.gold)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct DailyWisdomWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BodhDaily", provider: DailyProvider()) { entry in
            DailyWidgetView(entry: entry)
                .containerBackground(for: .widget) { BodhColor.forest }
        }
        .configurationDisplayName("Today's Wisdom")
        .description("Your verse for today. Choose in Bodh's settings whether it shows before you reveal it.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

@main
struct BodhWidgetBundle: WidgetBundle {
    var body: some Widget { DailyWisdomWidget() }
}
