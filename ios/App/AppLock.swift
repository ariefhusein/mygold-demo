import LocalAuthentication
import SwiftUI

/// Kunci Face ID. Bila Face ID gagal, iPhone menawarkan kode sandi HP.
@MainActor
final class AppLock: ObservableObject {
    @Published private(set) var isLocked: Bool
    @Published private(set) var isEnabled: Bool
    private var isAuthenticating = false
    #if DEBUG
    static var lastError = "tidak ada"
    #endif

    init() {
        let enabled = UserDefaults.standard.bool(forKey: "kunciAktif")
        isEnabled = enabled
        isLocked = enabled
    }

    /// Nama kunci di HP ini, atau nil bila HP belum memakai kode sandi sama sekali.
    static var methodName: String? {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return nil }
        context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Kode sandi HP"
        }
    }

    func lockIfEnabled() {
        if isEnabled && !isAuthenticating { isLocked = true }
    }

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        // Kode sandi HP yang dimatikan tidak boleh membuat catatan terkunci selamanya.
        if Self.methodName == nil { isLocked = false; return }
        if await authenticate("Buka catatan emasmu") { isLocked = false }
    }

    /// Menyalakan maupun mematikan kunci sama-sama perlu pembuktian pemilik HP.
    func setEnabled(_ enabled: Bool) async -> Bool {
        guard enabled != isEnabled else { return true }
        guard await authenticate(enabled ? "Nyalakan kunci MyGold ID" : "Matikan kunci MyGold ID") else { return false }
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "kunciAktif")
        return true
    }

    private func authenticate(_ reason: String) async -> Bool {
        isAuthenticating = true
        defer { isAuthenticating = false }
        let context = LAContext()
        context.localizedCancelTitle = "Batal"
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            #if DEBUG
            Self.lastError = "\(error)"
            #endif
            return false
        }
    }
}
