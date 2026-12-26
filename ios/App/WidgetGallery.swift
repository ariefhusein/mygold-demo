#if DEBUG
import SwiftUI

/// Hanya untuk mengecek tampilan widget saat pengujian.
struct WidgetGallery: View {
    @State private var prices: PriceFile?

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 22) {
                tile(158) { PriceSmallView(prices: prices) }
                tile(158) { GoalSmallView(goal: GoalSnapshot(purpose: "Beli Tanah", targetGram: 500, ownedGram: 185.5, hidden: false)) }
            }
            tile(338) { PriceMediumView(prices: prices) }
            HStack(spacing: 22) {
                tile(158) { GoalSmallView(goal: GoalSnapshot(purpose: "Sekolah Anak", targetGram: 25, ownedGram: 30, hidden: true)) }
                tile(158) { GoalSmallView(goal: nil) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.92).ignoresSafeArea())
        .task { prices = await SharedData.latestPrices() }
    }

    private func tile<Content: View>(_ width: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content().padding(16).frame(width: width, height: 158)
            .background(Palette.background).clipShape(RoundedRectangle(cornerRadius: 24))
    }
}
#endif
