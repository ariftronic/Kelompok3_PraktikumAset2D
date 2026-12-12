# Astra Star Quest

Game astronomi 2D Kelompok 3, Kelas B. Bantu Astra dan Bot-O memulihkan lima wilayah, menyelesaikan teka-teki, dan menemukan jalan pulang. Rapor belajar tersedia di peta misi.

## Main di browser

Cabang `gh-pages` berisi situs siap unggah. Untuk GitHub Pages, buka **Settings → Pages → Deploy from a branch**, pilih **gh-pages** dan **/ (root)**, lalu simpan. Untuk hosting statis lain, unggah semua isi cabang tersebut atau ekstrak `Astra-Web.zip` ke direktori situs. Pastikan `index.html` berada langsung di direktori itu. Jangan mengubah nama berkas pendamping.

Gunakan HTTPS atau localhost dan browser dengan WebGL 2. Server perlu menyajikan `.wasm` sebagai `application/wasm` dan `.pck` sebagai `application/octet-stream`. Aktifkan kompresi HTTP bila tersedia. Ekspor satu utas bisa berjalan tanpa header isolasi lintas asal. Baca [panduan ekspor web Godot](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html).

Klik **Mulai bermain** untuk mengaktifkan suara. Di ponsel, gunakan posisi mendatar. Progres tersimpan di penyimpanan lokal browser untuk situs itu. Menghapus data situs atau memakai mode privat dapat menghilangkan progres.

## Kontrol

| Aksi | Keyboard | Stik PS4 |
|---|---|---|
| Bergerak | A / D atau panah | Stik kiri / D-pad |
| Lompat | W atau ↑ | Silang |
| Terbang | Tahan Spasi | Tahan Kotak |
| Dash | Shift | L1 |
| Interaksi atau pindai | E | Segitiga |
| Jeda | P atau Esc | Options |

Kontrol sentuh muncul saat bermain di layar sentuh. Pilih jalur Penjaga Inti dengan tombol 1–3, panah, atau sentuh jalur.

## Build lokal

Gunakan Godot 4.7.2 standar dan [template ekspor dengan versi yang sama](https://godotengine.org/download/archive/4.7.2-stable/). Buka `project.godot` dan tekan F5. Untuk membuat paket dari PowerShell, pastikan perintah `godot` tersedia, lalu jalankan dari direktori proyek.

```powershell
New-Item -ItemType Directory -Force -Path dist/web,dist/windows
New-Item -ItemType File -Force -Path dist/.gdignore
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop"
godot --headless --path . --export-release Web
python -m http.server 8000 --bind 127.0.0.1 --directory dist/web
```

Buka [localhost](http://127.0.0.1:8000/) untuk menguji situs. Versi Windows x64 dapat dijalankan langsung dari `dist/windows/Astra-Star-Quest.exe`. Paket ekspor tidak menyertakan berkas pengujian. Untuk menguji alur lima misi dengan berkas simpan sementara, jalankan `godot --headless --path . --script res://tests/journey.gd`.
