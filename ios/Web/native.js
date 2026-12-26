// Tambahan khusus aplikasi iPhone. Berjalan setelah skrip utama di index.html.

// SHA-256 biasa. crypto.subtle tidak tersedia di alamat mygold-app://.
const sha256 = (() => {
  const K = [], H0 = [];
  const pecahan = x => ((x - Math.floor(x)) * 4294967296) | 0;
  for (let n = 2; K.length < 64; n++) {
    let prima = true;
    for (let i = 2; i * i <= n; i++) if (n % i === 0) { prima = false; break; }
    if (!prima) continue;
    if (H0.length < 8) H0.push(pecahan(Math.sqrt(n)));
    K.push(pecahan(Math.cbrt(n)));
  }
  const W = new Int32Array(64);
  return bytes => {
    const panjang = bytes.length, data = new Uint8Array(((panjang + 72) >> 6) << 6), view = new DataView(data.buffer);
    data.set(bytes);
    data[panjang] = 128;
    view.setUint32(data.length - 4, panjang * 8);
    const h = H0.slice();
    for (let awal = 0; awal < data.length; awal += 64) {
      let [a, b, c, d, e, f, g, k] = h;
      for (let i = 0; i < 64; i++) {
        if (i < 16) W[i] = view.getInt32(awal + i * 4);
        else {
          const x = W[i - 15], y = W[i - 2];
          W[i] = W[i - 16] + W[i - 7] + ((x >>> 7 | x << 25) ^ (x >>> 18 | x << 14) ^ (x >>> 3)) + ((y >>> 17 | y << 15) ^ (y >>> 19 | y << 13) ^ (y >>> 10));
        }
        const t1 = (k + ((e >>> 6 | e << 26) ^ (e >>> 11 | e << 21) ^ (e >>> 25 | e << 7)) + ((e & f) ^ (~e & g)) + K[i] + W[i]) | 0;
        const t2 = (((a >>> 2 | a << 30) ^ (a >>> 13 | a << 19) ^ (a >>> 22 | a << 10)) + ((a & b) ^ (a & c) ^ (b & c))) | 0;
        k = g; g = f; f = e; e = (d + t1) | 0; d = c; c = b; b = a; a = (t1 + t2) | 0;
      }
      [a, b, c, d, e, f, g, k].forEach((v, i) => { h[i] = (h[i] + v) | 0; });
    }
    const hasil = new Uint8Array(32), keluar = new DataView(hasil.buffer);
    h.forEach((v, i) => keluar.setInt32(i * 4, v));
    return hasil;
  };
})();
function sidikKuat(garam, sandi, putaran = 20000) {
  const isi = new TextEncoder().encode(garam + ':' + sandi);
  const gabung = new Uint8Array(32 + isi.length);
  gabung.set(isi, 32);
  for (let i = 0; i < putaran; i++) gabung.set(sha256(gabung));
  return [...gabung.subarray(0, 32)].map(b => b.toString(16).padStart(2, '0')).join('');
}

(() => {
  const { post, model, ios } = window.MyGoldNative;
  const $ = id => document.getElementById(id);
  const wrap = (name, after) => {
    const original = window[name];
    window[name] = function (...args) {
      const result = original.apply(this, args);
      after(...args);
      return result;
    };
  };

  // Fitur yang belum ada tidak ditampilkan di versi App Store
  const cetak = $('tx-cetak');
  cetak.parentElement.classList.replace('grid-cols-3', 'grid-cols-2');
  cetak.style.display = 'none';
  const cetakFilter = $('hf-cetak');
  cetakFilter.style.display = 'none';
  cetakFilter.parentElement.classList.replace('grid-cols-4', 'grid-cols-3');
  const backupRow = document.querySelector('[onclick="notifyBackupSoon()"]');
  document.querySelector('[onclick="openRateApp()"]').remove();
  $('btn-export-ios').remove();
  $('share-badge-play').parentElement.remove();
  // Apple melarang lencana App Store buatan sendiri dan logo Apple, jadi cukup tulisan
  $('share-badge-apple').style.display = 'none';
  const lencana = $('share-badge-apple').parentElement.querySelector('.text-left');
  lencana.style.textAlign = 'center';
  lencana.firstElementChild.textContent = 'Cari MyGold ID di';
  ['kyc-province', 'kyc-job'].forEach(id => {
    const label = $(id).parentElement.querySelector('label');
    label.insertAdjacentHTML('beforeend', ' <span style="text-transform:none;letter-spacing:0;font-weight:500">(boleh dilewati)</span>');
  });

  // Terjemahan Inggris baru sebagian, jadi pilihannya belum ditampilkan
  $('lg-en').closest('.card').style.display = 'none';

  // Kata sandi disimpan sebagai sidik SHA-256 berulang dengan garam acak milik HP ini, bukan sidik pendek versi web.
  const GARAM = 'mygold_garam';
  if (!localStorage.getItem(GARAM)) {
    localStorage.setItem(GARAM, [...crypto.getRandomValues(new Uint8Array(16))].map(b => b.toString(16).padStart(2, '0')).join(''));
  }
  window.simpleHash = sandi => 's2_' + sidikKuat(localStorage.getItem(GARAM), sandi);

  const infoAkun = [...document.querySelectorAll('#screen-auth p')].find(p => p.textContent.includes('lokal di browser'));
  infoAkun.innerHTML = infoAkun.innerHTML.replace('lokal di browser', 'di dalam iPhone');
  $('feedback-model').placeholder = 'Tipe iPhone, contoh: iPhone 15';

  // Isi yang digulir tidak bertabrakan dengan jam dan baterai
  document.body.insertAdjacentHTML('beforeend', '<div style="position:fixed;top:0;left:0;right:0;height:env(safe-area-inset-top);z-index:30;pointer-events:none;-webkit-backdrop-filter:blur(14px);backdrop-filter:blur(14px)"></div>');

  // Info HP untuk formulir masukan
  window.detectDevice = async () => ({ brand: 'Apple', model, system: `iOS ${ios} · layar ${screen.width}×${screen.height} · App Store` });

  // Lembar berbagi milik iPhone
  window.openShareSheet = async blob => {
    const dataUrl = await new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result);
      reader.onerror = reject;
      reader.readAsDataURL(blob);
    });
    await post('bagikan', { png: dataUrl.split(',')[1], nama: shareFileName() });
    return true;
  };

  // Warna bilah status dan data widget mengikuti layar dan catatan yang sedang dibuka
  let lastDark = null, lastGoal = null;
  function syncNative() {
    const gelap = document.documentElement.style.colorScheme === 'dark';
    if (gelap !== lastDark) post('tampilan', { gelap });
    lastDark = gelap;
    const goal = currentEmail && state.seenOnboarding ? {
      tujuan: state.goal.purpose, target: Number(state.goal.targetGram) || 0,
      punya: computePortfolio().totalWeight, sembunyi: Boolean(state.hideBalance)
    } : {};
    const text = JSON.stringify(goal);
    if (text !== lastGoal) post('target', goal);
    lastGoal = text;
  }
  ['switchScreen', 'applyTheme', 'renderPortfolio', 'setTheme'].forEach(name => wrap(name, syncNative));
  $('bottom-nav').addEventListener('click', () => post('getar'));

  // Akun terakhir dihapus: pengingatnya ikut dimatikan
  $('modal-confirm-btn').addEventListener('click', () => setTimeout(() => {
    if (!currentEmail && !Object.keys(getAccounts()).length && nyala('saklar-ingat')) post('pengingat', { nyala: false }).then(muatPengaturan);
  }));

  window.bukaDariWidget = name => { if (currentEmail && state.seenOnboarding) switchScreen(name); };

  // iOS kadang mengosongkan kanvas di tengah animasi; skalanya ikut hilang dan grafik tergambar sepertiga ukuran.
  Chart.register({
    id: 'jagaSkala',
    beforeDraw(chart) {
      const skala = chart.currentDevicePixelRatio;
      if (chart.ctx.getTransform().a !== skala) chart.ctx.setTransform(skala, 0, 0, skala, 0, 0);
    }
  });

  // Pengaturan: kunci dan pengingat
  const jamPilihan = Array.from({ length: 24 }, (_, h) => `<option value="${h}">${String(h).padStart(2, '0')}.00</option>`).join('');
  const tanggalPilihan = Array.from({ length: 28 }, (_, i) => `<option value="${i + 1}">Tanggal ${i + 1}</option>`).join('');
  const saklar = (id, label) => `<button type="button" id="${id}" role="switch" aria-checked="false" aria-label="${label}" class="w-11 h-6 rounded-full subtle-bg border border-theme relative transition shrink-0"><span class="w-4 h-4 rounded-full bg-white shadow absolute top-0.5 left-0.5 transition"></span></button>`;
  const pilihan = 'flex-1 px-3.5 py-2.5 rounded-xl subtle-bg border border-theme text-sm font-semibold text-main focus:outline-none';
  document.querySelector('#screen-settings .space-y-4').insertAdjacentHTML('afterbegin', `
    <div id="kartu-kunci" class="card rounded-2xl p-4 flex items-center justify-between gap-3">
      <div class="min-w-0">
        <p class="text-sm font-bold text-main">Kunci dengan <span id="nama-kunci">Face ID</span></p>
        <p id="ket-kunci" class="text-xs text-muted">Diminta setiap kali aplikasi dibuka</p>
      </div>
      ${saklar('saklar-kunci', 'Kunci aplikasi')}
    </div>
    <div class="card rounded-2xl p-4">
      <div class="flex items-center justify-between gap-3">
        <div class="min-w-0">
          <p class="text-sm font-bold text-main">Pengingat Menabung</p>
          <p class="text-xs text-muted">Notifikasi sebulan sekali</p>
        </div>
        ${saklar('saklar-ingat', 'Pengingat menabung')}
      </div>
      <div id="ingat-waktu" class="hidden flex gap-2" style="margin-top:12px">
        <select id="ingat-tanggal" aria-label="Tanggal pengingat" class="${pilihan}">${tanggalPilihan}</select>
        <select id="ingat-jam" aria-label="Jam pengingat" class="${pilihan}">${jamPilihan}</select>
      </div>
    </div>`);

  function setSaklar(id, on) {
    const el = $(id);
    el.setAttribute('aria-checked', String(on));
    el.style.background = on ? 'var(--accent-green)' : '';
    el.firstElementChild.style.transform = on ? 'translateX(20px)' : '';
  }
  const nyala = id => $(id).getAttribute('aria-checked') === 'true';

  async function muatPengaturan() {
    const now = await post('pengaturan');
    const bisaKunci = Boolean(now.namaKunci);
    $('nama-kunci').textContent = now.namaKunci || 'Face ID';
    $('ket-kunci').textContent = bisaKunci ? 'Diminta setiap kali aplikasi dibuka' : 'Nyalakan dulu kode sandi HP di Pengaturan iPhone';
    $('saklar-kunci').disabled = !bisaKunci && !now.kunci;
    setSaklar('saklar-kunci', now.kunci);
    setSaklar('saklar-ingat', now.ingat);
    $('ingat-waktu').classList.toggle('hidden', !now.ingat);
    $('ingat-tanggal').value = now.tanggal;
    $('ingat-jam').value = now.jam;
  }
  $('saklar-kunci').onclick = async () => {
    const mau = !nyala('saklar-kunci');
    const berhasil = await post('kunci', { nyala: mau });
    showToast(berhasil ? (mau ? 'Kunci dinyalakan' : 'Kunci dimatikan') : (mau ? 'Kunci belum menyala' : 'Kunci masih menyala'));
    await muatPengaturan();
  };
  async function simpanPengingat(mau) {
    const berhasil = await post('pengingat', { nyala: mau, tanggal: Number($('ingat-tanggal').value), jam: Number($('ingat-jam').value), menit: 0 });
    await muatPengaturan();
    if (berhasil) {
      showToast(mau ? `Diingatkan tiap tanggal ${$('ingat-tanggal').value}, pukul ${$('ingat-jam').selectedOptions[0].text}` : 'Pengingat dimatikan');
    } else {
      openModal('Notifikasi belum diizinkan', 'Izinkan notifikasi MyGold ID di Pengaturan iPhone, lalu nyalakan lagi pengingatnya.', 'Buka Pengaturan', () => post('bukaSetelan'));
    }
  }
  $('saklar-ingat').onclick = () => simpanPengingat(!nyala('saklar-ingat'));
  $('ingat-tanggal').onchange = $('ingat-jam').onchange = () => simpanPengingat(true);
  wrap('switchScreen', name => { if (name === 'settings') muatPengaturan(); });
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') muatPengaturan(); });

  // Memindahkan catatan dari versi web, lewat berkas yang dibuat di sana
  backupRow.insertAdjacentHTML('beforebegin', `
    <label class="w-full px-4 py-3.5 flex items-center justify-between text-left" style="cursor:pointer">
      <div>
        <p class="text-sm font-semibold text-main">Ambil Catatan dari Versi Web</p>
        <p class="text-[11px] text-muted">Pilih berkas pindahan dari situs MyGold ID</p>
      </div>
      <svg class="w-4 h-4 c-green shrink-0" fill="none" stroke="currentColor" stroke-width="2.1" viewBox="0 0 24 24"><path d="M12 3v12M7 10l5 5 5-5M5 21h14"/></svg>
      <input id="berkas-pindahan" type="file" accept=".json,application/json" class="hidden">
    </label>`);
  backupRow.remove();

  const teks = (v, max = 200) => typeof v === 'string' ? v.slice(0, max) : '';
  const angka = v => Number.isFinite(v) && v >= 0 ? v : 0;
  const foto = v => typeof v === 'string' && /^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$/.test(v) ? v : '';
  // Isi berkas tidak dipercaya begitu saja: hanya bentuk yang dikenal yang diambil.
  function bacaPindahan(raw) {
    const data = JSON.parse(raw);
    if (data?.app !== 'mygold-id' || data.jenis !== 'pindahan' || !Array.isArray(data.state?.transactions)) throw new Error('format');
    const known = kind => (kind === 'fisik' ? FISIK_BRANDS : DIGITAL_PLATFORMS).map(x => x.id);
    const stamp = Date.now();
    const transactions = data.state.transactions.flatMap((t, i) => {
      const date = teks(t?.date, 10);
      if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !(angka(t.totalWeight) > 0)) return [];
      const base = {
        id: `${stamp}${String(i).padStart(4, '0')}`, type: t.type, date, qty: Math.max(1, Math.round(angka(t.qty))),
        unitWeight: angka(t.unitWeight), totalWeight: t.totalWeight, totalPrice: angka(t.totalPrice), serial: teks(t.serial)
      };
      if (t.type === 'cetak') {
        return known('fisik').includes(t.toBrandId) ? [{ ...base, fromKey: teks(t.fromKey), fromName: teks(t.fromName), toBrandId: t.toBrandId, printingFee: angka(t.printingFee) }] : [];
      }
      if (!['beli', 'jual'].includes(t.type) || !['fisik', 'digital'].includes(t.kind) || !known(t.kind).includes(t.entityId)) return [];
      return [{ ...base, kind: t.kind, entityId: t.entityId, subName: teks(t.subName, 60), note: teks(t.note, 500), invoiceImg: foto(t.invoiceImg), invoiceName: teks(t.invoiceName) }];
    });
    const goal = data.state.goal || {};
    return {
      transactions, dilewati: data.state.transactions.length - transactions.length, avatarImg: foto(data.state.avatarImg),
      goal: angka(goal.targetGram) > 0 && DURATIONS.includes(goal.months) && teks(goal.purpose, 60)
        ? { targetGram: goal.targetGram, purpose: teks(goal.purpose, 60), months: goal.months } : null
    };
  }
  $('berkas-pindahan').onchange = async event => {
    const file = event.target.files[0];
    event.target.value = '';
    if (!file) return;
    let hasil;
    try { hasil = bacaPindahan(await file.text()); } catch (e) { showToast('Berkas ini bukan pindahan dari MyGold ID'); return; }
    if (!hasil.transactions.length) { showToast('Tidak ada transaksi di berkas ini'); return; }
    const lama = state.transactions.length;
    openModal('Ambil catatan ini?', `${hasil.transactions.length} transaksi dimasukkan ke akun <strong>${esc(currentEmail)}</strong>.` +
      (hasil.dilewati ? ` ${hasil.dilewati} transaksi tidak terbaca dan dilewati.` : '') +
      (lama ? ` ${lama} transaksi yang sekarang ada di akun ini akan diganti.` : ''), 'Ambil', () => {
      const sebelum = { ...state };
      state.transactions = hasil.transactions;
      if (hasil.goal) state.goal = hasil.goal;
      if (hasil.avatarImg) state.avatarImg = hasil.avatarImg;
      if (!persistState()) { state = sebelum; return; }
      updateGreeting();
      renderPortfolio();
      switchScreen('beranda');
      showToast(`${hasil.transactions.length} transaksi sudah dipindahkan`);
    }, lama > 0);
  };

  // Pertama kali dibuka tanpa internet: pakai harga yang ikut dibawa aplikasi
  if (!localStorage.getItem(LIVE_CACHE_KEY)) {
    fetch('prices.json').then(r => r.json()).then(data => { if (!liveLatestDate) applyLivePrices(data, false); }).catch(() => {});
  }

  syncNative();
  muatPengaturan();
  post('siap');
})();
