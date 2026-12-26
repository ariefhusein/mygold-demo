import Foundation

/// Data yang dibagikan aplikasi ke widget lewat App Group.
enum SharedData {
    static let group = "group.io.github.ariefhusein.mygold"
    static let pricesURL = URL(string: "https://raw.githubusercontent.com/ariefhusein/mygold-prices/main/prices.json")!
    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }

    static var goal: GoalSnapshot? {
        get { defaults.data(forKey: "goal").flatMap { try? JSONDecoder().decode(GoalSnapshot.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "goal") }
    }

    static var prices: PriceFile? {
        get { defaults.data(forKey: "prices").flatMap { try? JSONDecoder().decode(PriceFile.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "prices") }
    }

    /// Harga terbaru dari internet; bila gagal, harga terakhir yang tersimpan.
    static func latestPrices() async -> PriceFile? {
        var request = URLRequest(url: pricesURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        if let (data, response) = try? await URLSession.shared.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let fresh = try? JSONDecoder().decode(PriceFile.self, from: data) {
            prices = fresh
            return fresh
        }
        return prices
    }
}

struct GoalSnapshot: Codable, Equatable {
    var purpose: String
    var targetGram: Double
    var ownedGram: Double
    var hidden: Bool

    var fraction: Double { targetGram > 0 ? max(0, ownedGram / targetGram) : 0 }
    var percentText: String { "\(Int((fraction * 100).rounded()))%" }
    var gramText: String { hidden ? "Berat disembunyikan" : "\(Format.gram(ownedGram)) dari \(Format.gram(targetGram))" }
}

struct PriceFile: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var jual: Double?
        var buyback: Double?
        var change_rp: Double?
        var date: String?
    }
    struct Latest: Codable, Equatable {
        var antam: Entry?
        var galeri24: Entry?
        var ubs: Entry?
    }
    var date: String?
    var latest: Latest
}

enum Format {
    private static let idLocale = Locale(identifier: "id_ID")

    static func rupiah(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "Rp" + value.formatted(.number.precision(.fractionLength(0)).locale(idLocale))
    }

    static func gram(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(idLocale)) + " g"
    }

    static func change(_ value: Double?) -> String {
        guard let value else { return "" }
        if value == 0 { return "Tetap" }
        return (value > 0 ? "▲ " : "▼ ") + rupiah(abs(value))
    }

    /// "2026-12-26" menjadi "26 Des"
    static func day(_ iso: String?) -> String {
        guard let iso, let date = try? Date(iso, strategy: .iso8601.year().month().day()) else { return "" }
        var style = Date.FormatStyle(locale: idLocale).day().month(.abbreviated)
        style.timeZone = .gmt
        return date.formatted(style)
    }
}
