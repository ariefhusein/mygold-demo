import XCTest

/// Langkah di dalam halaman dijalankan lewat UJI_JS (tombol yang sama dengan pengguna);
/// tes ini memeriksa hasilnya, mengambil gambar, dan menangani dialog milik iOS.
final class AlurUtama: XCTestCase {
    private let app = XCUIApplication()
    private let papan = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private let berkas = "/tmp/mygold-uji-hasil.txt"

    private static let bantuan = """
    const jeda = ms => new Promise(r => setTimeout(r, ms));
    const el = id => document.getElementById(id);
    const terlihat = e => e && e.offsetParent !== null;
    const klik = async teks => {
      const b = [...document.querySelectorAll('button')].find(x => terlihat(x) && !x.disabled && x.innerText.replace(/\\s+/g, ' ').includes(teks));
      if (!b) throw new Error('Tombol tidak ada: ' + teks);
      b.click(); await jeda(700);
    };
    const isi = (id, v) => { const e = el(id); e.value = v; e.dispatchEvent(new Event('input', { bubbles: true })); e.dispatchEvent(new Event('change', { bubbles: true })); };
    const adaSegera = () => [...document.querySelectorAll('body *')].some(e => terlihat(e) && e.children.length === 0 && /coming soon/i.test(e.textContent));
    const tunggu = async (cek, ms) => { const t0 = Date.now(); while (!cek() && Date.now() - t0 < ms) await jeda(300); };
    await jeda(2500);

    """

    override func setUp() { continueAfterFailure = false }

    private func foto(_ nama: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = nama
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func buka(_ langkah: String) {
        app.terminate()
        try? FileManager.default.removeItem(atPath: berkas)
        app.launchEnvironment = ["UJI_JS": Self.bantuan + langkah, "UJI_HASIL": berkas]
        app.launch()
    }

    @discardableResult
    private func hasil(_ detik: TimeInterval = 120) throws -> String {
        let batas = Date().addingTimeInterval(detik)
        while Date() < batas {
            if let isi = try? String(contentsOfFile: berkas, encoding: .utf8) {
                print("HASIL: \(isi)")
                XCTAssertFalse(isi.hasPrefix("GAGAL"), isi)
                Thread.sleep(forTimeInterval: 1.5)
                return isi
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        foto("tanpa-hasil")
        XCTFail("Tidak ada hasil dari halaman")
        return ""
    }

    func test1_DaftarDanCatat() throws {
        buka("await jeda(8000); return ui.screen;")
        try hasil(); foto("01-layar-depan")

        buka("""
        await klik('Mulai & Atur Target');
        isi('auth-email', 'budi@contoh.id'); isi('auth-pass', 'rahasia1'); isi('auth-pass2', 'rahasia1');
        await klik('Buat Akun'); await jeda(2600);
        isi('kyc-name', 'Budi'); await klik('Lainnya'); isi('kyc-purpose-custom', 'Beli Tanah'); isi('kyc-purpose-gram', '500');
        el('screen-kyc').scrollTop = 330; await jeda(300);
        return ui.screen;
        """)
        try hasil(); foto("02-target")

        // Akun sudah tersimpan walau target belum; provinsi dan pekerjaan sengaja kosong
        buka("""
        isi('kyc-name', 'Budi'); await klik('Lainnya'); isi('kyc-purpose-custom', 'Beli Tanah'); isi('kyc-purpose-gram', '500');
        await klik('Simpan & Mulai');
        for (const [berat, harga] of [['50 g', '115.000.000'], ['25 g', '58.000.000']]) {
          await klik('Tambah'); if (adaSegera()) throw new Error('Coming Soon di Tambah');
          await klik(berat); isi('input-price', harga); await klik('Simpan Pembelian');
        }
        await klik('Tambah'); await klik('Emas digital'); isi('input-weight', '10'); isi('input-price', '23.000.000'); await klik('Simpan Pembelian');
        await jeda(3000);
        return state.transactions.length + ' transaksi, ' + computePortfolio().totalWeight + ' g';
        """)
        let simpan = try hasil(150); foto("03-beranda")
        XCTAssertTrue(simpan.contains("3 transaksi, 85 g") && simpan.contains("Beli Tanah 85.0/500.0"), simpan)
    }

    func test2_BukaUlangDanLayarLain() throws {
        buka("await klik('Tambah'); return currentEmail + ' ' + state.transactions.length + ' transaksi';")
        let ulang = try hasil(); foto("04-tambah")
        XCTAssertTrue(ulang.contains("budi@contoh.id 3 transaksi"), "Catatan hilang: \(ulang)")
        buka("await klik('Harga'); await jeda(4000); const c = goldChartInstance; return el('home-price-status').textContent + ' · skala ' + (c.ctx.getTransform().a === c.currentDevicePixelRatio ? 'benar' : 'salah');")
        let harga = try hasil(); foto("05-harga")
        XCTAssertTrue(harga.contains("Harga per") && harga.contains("skala benar"), harga)
        buka("await klik('Riwayat'); return 'ok';")
        try hasil(); foto("06-riwayat")
        buka("await klik('Profil'); if (adaSegera()) throw new Error('Coming Soon di Profil'); return 'ok';")
        try hasil(); foto("07-profil")
        buka("""
        logoutAccount(); await jeda(500);
        await klik('budi@contoh.id'); if (currentEmail || ui.screen !== 'auth') throw new Error('Akun terbuka tanpa kata sandi');
        isi('auth-pass', 'salah123'); submitEmailAuth(); if (currentEmail) throw new Error('Kata sandi salah diterima');
        isi('auth-pass', 'rahasia1'); submitEmailAuth(); await jeda(700);
        return currentEmail + ' ' + ui.screen + ' ' + state.transactions.length;
        """)
        XCTAssertTrue(try hasil().contains("budi@contoh.id beranda 3"))
        buka("setTheme('dark'); await klik('Beranda'); await jeda(1200); return state.theme;")
        try hasil(); foto("08-beranda-gelap")
        buka("setTheme('light'); return state.theme;")
        try hasil()
    }

    func test3_Bagikan() throws {
        buka("openShareModal(); const g = el('share-caricature-img'), t0 = Date.now(); await Promise.race([g.decode(), jeda(40000)]); await jeda(1500); return el('share-goal-label').textContent + ' · gambar ' + g.naturalWidth + ' px, ' + (Date.now() - t0) + ' ms';")
        let kartu = try hasil(120); foto("09-kartu-bagikan")
        XCTAssertTrue(kartu.contains("Beli Tanah") && kartu.contains("gambar 480 px"), kartu)
        buka("openShareModal(); await jeda(800); const t0 = Date.now(); await klik('Simpan Gambar'); while (!el('toast').textContent && Date.now() - t0 < 60000) await jeda(500); return el('toast').textContent + ' ' + (Date.now() - t0) + ' ms';")
        let bagi = try hasil(150)
        Thread.sleep(forTimeInterval: 6)
        foto("10-lembar-berbagi")
        XCTAssertEqual(app.state, .runningForeground, "Aplikasi tertutup saat lembar berbagi dibuka")
        XCTAssertTrue(bagi.contains("Simpan Gambar"), bagi)
    }

    func test4_Pengingat() throws {
        buka("switchScreen('settings'); await jeda(800); el('saklar-ingat').click(); await tunggu(() => el('saklar-ingat').getAttribute('aria-checked') === 'true', 80000); return el('saklar-ingat').getAttribute('aria-checked') + ' ' + el('ingat-tanggal').value;")
        let izin = papan.buttons.matching(NSPredicate(format: "label IN {'Allow', 'Izinkan'}")).firstMatch
        XCTAssertTrue(izin.waitForExistence(timeout: 30), "Dialog izin notifikasi tidak muncul")
        foto("11-izin-notifikasi")
        izin.tap()
        XCTAssertTrue(try hasil(120).contains("true 1")); foto("12-pengaturan")
    }

    /// Memastikan pengirim kode bisa dihubungi dari dalam aplikasi. Permintaan ini sengaja ditolak, jadi tidak ada email terkirim.
    func test9_LupaKataSandi() throws {
        buka("const r = await fetch(FORGOT_URL, { method: 'POST', body: JSON.stringify({ aksi: 'uji', email: 'uji@contoh.id' }) }); return JSON.stringify(await r.json());")
        let jawaban = try hasil(); XCTAssertTrue(jawaban.contains("\"alasan\":\"aksi\""), jawaban)
    }

    func test8_HapusAkun() throws {
        buka("""
        await klik('Profil'); await klik('Hapus Akun & Semua Data'); await klik('Hapus Semua'); await jeda(2500);
        return Object.keys(getAccounts()).length + ' akun ' + ui.screen + ' ' + state.transactions.length + ' pengingat ' + el('saklar-ingat').getAttribute('aria-checked');
        """)
        let hapus = try hasil(); foto("20-akun-terhapus")
        XCTAssertTrue(hapus.contains("0 akun auth 0 pengingat false") && hapus.contains("widget: kosong"), hapus)
    }

    // Skrip di luar tes terus mengirim "wajah cocok" ke simulasi
    func test5_Kunci() throws {
        // Simulasi kadang menolak percobaan pertama; tiap pesan dicatat supaya kegagalan tidak tersembunyi
        buka("""
        switchScreen('settings'); await jeda(2000);
        const catatan = [], menyala = () => el('saklar-kunci').getAttribute('aria-checked') === 'true';
        for (let i = 0; i < 3 && !menyala(); i++) {
          el('toast').textContent = ''; el('saklar-kunci').click();
          await tunggu(() => el('toast').textContent, 40000); await jeda(1000);
          catatan.push(el('toast').textContent || 'tanpa jawaban');
        }
        return menyala() + ' [' + catatan.join(', ') + ']';
        """)
        let kunci = try hasil(180); foto("13-kunci-menyala")
        XCTAssertTrue(kunci.hasPrefix("true"), "Kunci tidak menyala: \(kunci)")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        for i in 1...4 { foto("14-terkunci-\(i)"); Thread.sleep(forTimeInterval: 1.5) }
        Thread.sleep(forTimeInterval: 8)
        foto("15-terbuka-lagi")
    }

    func test6_WidgetGaleri() {
        app.launchArguments = ["-galeriWidget"]
        app.launch()
        Thread.sleep(forTimeInterval: 4)
        foto("16-widget")
    }

    func test7_WidgetDiLayarUtama() throws {
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        papan.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).press(forDuration: 3)
        let ubah = papan.buttons["Edit"]
        guard ubah.waitForExistence(timeout: 15) else { foto("17-layar-utama"); throw XCTSkip("Tombol Edit tidak ada") }
        ubah.tap()
        let tambah = papan.buttons["Add Widget"]
        guard tambah.waitForExistence(timeout: 10) else { foto("17-layar-utama"); throw XCTSkip("Menu widget tidak ada") }
        tambah.tap()
        let cari = papan.searchFields.firstMatch
        guard cari.waitForExistence(timeout: 20) else { foto("17-layar-utama"); throw XCTSkip("Kolom cari tidak ada") }
        cari.tap(); cari.typeText("MyGold")
        Thread.sleep(forTimeInterval: 4)
        foto("17-cari-widget")
        let baris = papan.cells.matching(NSPredicate(format: "label CONTAINS 'MyGold'")).firstMatch
        guard baris.waitForExistence(timeout: 10) else { throw XCTSkip("MyGold tidak ada di daftar widget") }
        baris.tap()
        Thread.sleep(forTimeInterval: 4)
        foto("18-pilih-widget")
        papan.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        Thread.sleep(forTimeInterval: 3)
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 15)
        foto("19-widget-di-layar-utama")
    }
}
