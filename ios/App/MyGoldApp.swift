import SwiftUI

@main
struct MyGoldApp: App {
    @StateObject private var lock = AppLock()
    @StateObject private var web = WebModel()
    @Environment(\.scenePhase) private var phase
    // Dialog Face ID sendiri membuat aplikasi sempat tidak aktif; tanpa penanda ini, menekan Batal memunculkannya lagi terus.
    @State private var shouldAskUnlock = true

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-galeriWidget") {
                WidgetGallery()
            } else {
                content
            }
            #else
            content
            #endif
        }
    }

    private var content: some View {
        ZStack {
            WebScreen(model: web).ignoresSafeArea()
            // Isi catatan tidak terlihat di pemilih aplikasi selama kunci menyala.
            if lock.isLocked || (lock.isEnabled && phase != .active) {
                LockScreen(showsButton: lock.isLocked) { Task { await lock.unlock() } }
            }
        }
        .preferredColorScheme(web.isDark || lock.isLocked ? .dark : .light)
        .onAppear { web.lock = lock }
        .onOpenURL { url in web.open(screen: url.host() ?? "") }
        .onChange(of: phase, initial: true) { _, now in
            if now == .background {
                shouldAskUnlock = true
                lock.lockIfEnabled()
                // Lembar berbagi dan pemilih berkas tampil di atas layar kunci, jadi ditutup dulu.
                if lock.isLocked { web.dismissSheets() }
            }
            if now == .active, shouldAskUnlock {
                shouldAskUnlock = false
                Task { await lock.unlock() }
            }
        }
    }
}

struct LockScreen: View {
    let showsButton: Bool
    let unlock: () -> Void

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            VStack(spacing: 18) {
                Image("Logo").resizable().frame(width: 88, height: 88).clipShape(RoundedRectangle(cornerRadius: 20))
                Text("MyGold ID").font(.title2.weight(.heavy)).foregroundStyle(.white)
                if showsButton {
                    Text("Catatanmu terkunci").font(.subheadline).foregroundStyle(.white.opacity(0.75))
                    Button(action: unlock) {
                        Label("Buka kunci", systemImage: "lock.open.fill")
                            .font(.headline).padding(.horizontal, 26).padding(.vertical, 13)
                            .background(Palette.gold, in: Capsule()).foregroundStyle(Palette.deep)
                    }
                    .padding(.top, 8)
                }
            }
        }
    }
}
