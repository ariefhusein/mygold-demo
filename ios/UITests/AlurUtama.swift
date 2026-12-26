import XCTest

final class AlurUtama: XCTestCase {
    private let app = XCUIApplication()
    private var web: XCUIElement { app.webViews.firstMatch }

    override func setUp() { continueAfterFailure = false }

    private func foto(_ nama: String) {
        Thread.sleep(forTimeInterval: 1.2)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = nama
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func ketuk(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let item = web.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", label)).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 15), "Tombol \(label) tidak ada", file: file, line: line)
        item.tap()
    }

    private func isi(_ field: XCUIElement, _ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(field.waitForExistence(timeout: 10), "Kolom tidak ada", file: file, line: line)
        field.tap()
        field.typeText(text)
        let selesai = app.toolbars.buttons.element(boundBy: app.toolbars.buttons.count - 1)
        if selesai.exists { selesai.tap() }
    }

    private func daftar() {
        app.launch()
        XCTAssertTrue(web.waitForExistence(timeout: 30))
        foto("01-layar-depan")
        ketuk("Mulai")
        isi(web.textFields.firstMatch, "budi@contoh.id")
        isi(web.secureTextFields.element(boundBy: 0), "rahasia1")
        isi(web.secureTextFields.element(boundBy: 1), "rahasia1")
        foto("02-daftar")
        ketuk("Buat Akun")
        XCTAssertTrue(web.staticTexts["Atur target emasmu"].waitForExistence(timeout: 10))
        foto("03-target")
        // Provinsi dan pekerjaan sengaja dilewati
        ketuk("Simpan & Mulai")
        XCTAssertTrue(web.staticTexts["Rekap Aset"].waitForExistence(timeout: 10) || web.buttons["Beranda"].exists)
    }

    private func izinkanBilaDiminta() {
        let papan = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for nama in ["Allow", "Izinkan", "OK", "Continue"] where papan.buttons[nama].waitForExistence(timeout: nama == "Allow" ? 4 : 0.3) {
            papan.buttons[nama].tap()
            return
        }
    }

    func test1_AlurLengkap() {
        daftar()
        ketuk("Tambah")
        XCTAssertTrue(web.staticTexts["Catat Transaksi"].waitForExistence(timeout: 5))
        XCTAssertFalse(web.staticTexts["Coming Soon PRO"].exists)
        ketuk("25 g")
        ketuk("Pakai estimasi")
        foto("04-tambah")
        ketuk("Simpan Pembelian")
        XCTAssertTrue(web.staticTexts["Rekap Aset"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 2.5)
        foto("05-beranda")
        ketuk("Harga")
        foto("06-harga")
        ketuk("Profil")
        foto("07-profil")
        XCTAssertFalse(web.staticTexts["Coming Soon PRO"].exists)

        // Catatan harus tetap ada setelah aplikasi dimatikan total
        app.terminate()
        app.launch()
        XCTAssertTrue(web.staticTexts["Rekap Aset"].waitForExistence(timeout: 20), "Akun hilang setelah dibuka ulang")
        XCTAssertTrue(web.staticTexts.matching(NSPredicate(format: "label CONTAINS '25 g'")).firstMatch.exists, "Catatan hilang")
    }

    func test2_BagikanGambar() {
        app.launch()
        ketuk("Profil")
        ketuk("Bagikan Progres Tabungan")
        foto("08-kartu-bagikan")
        ketuk("Simpan Gambar")
        let lembar = app.otherElements["ActivityListView"]
        XCTAssertTrue(lembar.waitForExistence(timeout: 15), "Lembar berbagi tidak muncul")
        foto("09-lembar-berbagi")
    }

    func test3_PengingatDanKunci() {
        app.launch()
        ketuk("Profil")
        web.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'pengaturan' OR identifier CONTAINS 'settings'")).firstMatch.tap()
        XCTAssertTrue(web.staticTexts["Pengingat Menabung"].waitForExistence(timeout: 5))
        web.switches["Pengingat menabung"].tap()
        izinkanBilaDiminta()
        XCTAssertTrue(web.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Diingatkan tiap tanggal'")).firstMatch.waitForExistence(timeout: 8))
        web.switches["Kunci aplikasi"].tap()
        // Skrip di luar tes mengirim "wajah cocok" ke simulator
        izinkanBilaDiminta()
        XCTAssertTrue(web.staticTexts["Kunci dinyalakan"].waitForExistence(timeout: 25))
        foto("10-pengaturan")

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        foto("11-terkunci")
        XCTAssertTrue(web.staticTexts["Pengingat Menabung"].waitForExistence(timeout: 25))
        XCTAssertTrue(app.buttons["Buka kunci"].waitForNonExistence(timeout: 25), "Kunci tidak terbuka")
    }

    func test4_Widget() {
        app.launchArguments = ["-galeriWidget"]
        app.launch()
        Thread.sleep(forTimeInterval: 4)
        foto("12-widget")
    }
}
