import SwiftUI
import WidgetKit

@main
struct MyGoldWidgets: WidgetBundle {
    var body: some Widget {
        PriceWidget()
        GoalWidget()
    }
}

struct PriceEntry: TimelineEntry {
    let date: Date
    let prices: PriceFile?
}

struct PriceProvider: TimelineProvider {
    func placeholder(in context: Context) -> PriceEntry { PriceEntry(date: .now, prices: SharedData.prices) }

    func getSnapshot(in context: Context, completion: @escaping (PriceEntry) -> Void) {
        Task { completion(PriceEntry(date: .now, prices: await SharedData.latestPrices())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PriceEntry>) -> Void) {
        Task {
            let entry = PriceEntry(date: .now, prices: await SharedData.latestPrices())
            // Harga berubah sekali sehari sekitar pukul 10.40 WIB; iOS menentukan sendiri waktu pastinya.
            completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(2 * 3600))))
        }
    }
}

struct PriceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PriceWidget", provider: PriceProvider()) { entry in
            PriceWidgetView(prices: entry.prices)
                .containerBackground(for: .widget) { Palette.background }
                .widgetURL(URL(string: "mygoldid://harga"))
        }
        .configurationDisplayName("Harga Emas")
        .description("Harga jual dan buyback terbaru.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct PriceWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let prices: PriceFile?

    var body: some View {
        switch family {
        case .systemMedium:
            PriceMediumView(prices: prices)
        case .accessoryInline:
            Text("Antam \(Format.rupiah(prices?.latest.antam?.jual))")
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text("Antam per gram").font(.caption2)
                Text(Format.rupiah(prices?.latest.antam?.jual)).font(.headline).minimumScaleFactor(0.7).lineLimit(1)
                Text("Buyback \(Format.rupiah(prices?.latest.antam?.buyback))").font(.caption2).minimumScaleFactor(0.7).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            PriceSmallView(prices: prices)
        }
    }
}

struct GoalEntry: TimelineEntry {
    let date: Date
    let goal: GoalSnapshot?
}

struct GoalProvider: TimelineProvider {
    func placeholder(in context: Context) -> GoalEntry {
        GoalEntry(date: .now, goal: GoalSnapshot(purpose: "Target emas", targetGram: 25, ownedGram: 10, hidden: false))
    }

    func getSnapshot(in context: Context, completion: @escaping (GoalEntry) -> Void) {
        completion(context.isPreview && SharedData.goal == nil ? placeholder(in: context) : GoalEntry(date: .now, goal: SharedData.goal))
    }

    // Aplikasi meminta widget diperbarui setiap kali catatan atau target berubah.
    func getTimeline(in context: Context, completion: @escaping (Timeline<GoalEntry>) -> Void) {
        completion(Timeline(entries: [GoalEntry(date: .now, goal: SharedData.goal)], policy: .never))
    }
}

struct GoalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GoalWidget", provider: GoalProvider()) { entry in
            GoalWidgetView(goal: entry.goal)
                .containerBackground(for: .widget) { Palette.background }
                .widgetURL(URL(string: "mygoldid://beranda"))
        }
        .configurationDisplayName("Target Emas")
        .description("Kemajuan target tabungan emasmu.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct GoalWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let goal: GoalSnapshot?

    var body: some View {
        if family == .accessoryCircular {
            Gauge(value: min(1, goal?.fraction ?? 0)) {
                Image(systemName: "target")
            } currentValueLabel: {
                Text(goal?.percentText ?? "—")
            }
            .gaugeStyle(.accessoryCircular)
        } else {
            GoalSmallView(goal: goal)
        }
    }
}
