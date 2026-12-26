#!/bin/sh
# Menyalin halaman web ke dalam aplikasi, lalu membuat proyek Xcode.
set -e
cd "$(dirname "$0")"
rm -rf build && mkdir -p build/Web
cp ../index.html ../privacy.html ../icon-192.png build/Web/
cp -R ../vendor build/Web/
cp Web/native.js build/Web/
# Harga terakhir ikut dibawa, supaya angka tetap ada saat pertama dibuka tanpa internet.
curl -fsSL https://raw.githubusercontent.com/ariefhusein/mygold-prices/main/prices.json -o build/Web/prices.json
python3 - <<'PY'
path = 'build/Web/index.html'
html = open(path, encoding='utf-8').read()
assert html.count('</body>') == 1
html = html.replace('</body>', '<script src="native.js"></script>\n</body>').replace('<link rel="manifest" href="manifest.json">', '')
open(path, 'w', encoding='utf-8').write(html)
PY
xcodegen generate
