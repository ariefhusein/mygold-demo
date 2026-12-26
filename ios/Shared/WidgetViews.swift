import SwiftUI

enum Palette {
    static let green = Color(red: 0x05 / 255, green: 0x96 / 255, blue: 0x69 / 255)
    static let deep = Color(red: 0x06 / 255, green: 0x4E / 255, blue: 0x3B / 255)
    static let gold = Color(red: 0xF5 / 255, green: 0xC0 / 255, blue: 0x4E / 255)
    static let red = Color(red: 0xFF / 255, green: 0x9A / 255, blue: 0xA8 / 255)
    static let mint = Color(red: 0x7D / 255, green: 0xF0 / 255, blue: 0xC0 / 255)
    static let background = LinearGradient(colors: [deep, Color(red: 0x03 / 255, green: 0x2B / 255, blue: 0x21 / 255)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct PriceSmallView: View {
    let prices: PriceFile?

    var body: some View {
        let antam = prices?.latest.antam
        VStack(alignment: .leading, spacing: 0) {
            Text("Antam per gram").font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.75))
            Text(Format.rupiah(antam?.jual))
                .font(.system(size: 22, weight: .heavy)).foregroundStyle(.white)
                .minimumScaleFactor(0.6).lineLimit(1).padding(.top, 2)
            ChangeText(value: antam?.change_rp)
            Spacer(minLength: 6)
            Text("Buyback").font(.caption2).foregroundStyle(.white.opacity(0.75))
            Text(Format.rupiah(antam?.buyback)).font(.footnote.weight(.bold)).foregroundStyle(Palette.gold)
                .minimumScaleFactor(0.7).lineLimit(1)
            Text("Per \(Format.day(antam?.date ?? prices?.date))").font(.system(size: 10)).foregroundStyle(.white.opacity(0.6)).padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct PriceMediumView: View {
    let prices: PriceFile?

    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Text("Harga emas per gram").font(.caption.weight(.bold)).foregroundStyle(.white)
                Spacer()
                Text("Per \(Format.day(prices?.date))").font(.system(size: 10)).foregroundStyle(.white.opacity(0.7))
            }
            row("Antam", prices?.latest.antam, day: prices?.date)
            row("Galeri24", prices?.latest.galeri24, day: prices?.date)
            row("UBS", prices?.latest.ubs, day: prices?.date)
        }
        .frame(maxHeight: .infinity)
    }

    private func row(_ name: String, _ entry: PriceFile.Entry?, day: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).font(.footnote.weight(.semibold)).foregroundStyle(.white)
            // Tanggal ditulis hanya bila harga merek ini lebih lama dari tanggal di judul
            if let own = entry?.date, own != day {
                Text(Format.day(own)).font(.system(size: 9.5)).foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
            ChangeText(value: entry?.change_rp)
            VStack(alignment: .trailing, spacing: 0) {
                Text(Format.rupiah(entry?.jual)).font(.footnote.weight(.heavy)).foregroundStyle(.white)
                Text("Buyback \(Format.rupiah(entry?.buyback))").font(.system(size: 9.5)).foregroundStyle(Palette.gold)
            }
            .lineLimit(1)
            .frame(width: 122, alignment: .trailing)
        }
    }
}

struct ChangeText: View {
    let value: Double?

    var body: some View {
        Text(Format.change(value))
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle((value ?? 0) < 0 ? Palette.red : (value ?? 0) > 0 ? Palette.mint : .white.opacity(0.7))
            .lineLimit(1)
    }
}

struct GoalRing: View {
    let fraction: Double
    var lineWidth: CGFloat = 9

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.18), lineWidth: lineWidth)
            Circle().trim(from: 0, to: min(1, fraction))
                .stroke(Palette.gold, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
    }
}

struct GoalSmallView: View {
    let goal: GoalSnapshot?

    var body: some View {
        if let goal {
            VStack(spacing: 6) {
                ZStack {
                    GoalRing(fraction: goal.fraction)
                    Text(goal.percentText).font(.system(size: 20, weight: .heavy)).foregroundStyle(.white)
                        .minimumScaleFactor(0.5).lineLimit(1).padding(16)
                }
                Text(goal.purpose).font(.footnote.weight(.bold)).foregroundStyle(.white).lineLimit(1)
                Text(goal.gramText).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "target").font(.title).foregroundStyle(Palette.gold)
                Text("Buka MyGold ID untuk mengatur target").font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
