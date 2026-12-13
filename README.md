# Astra Star Quest 2.0 — Sinyal Pulang

Petualangan astronomi 2D Kelompok 3, Kelas B. Astra dan Bot-O mencari asal dua kedipan pendek dan satu panjang. Pulihkan tiga terminal di setiap wilayah, lalu masuk ke kubah. Peninggalan, kostum, dan tantangan waktu bersifat opsional.

## Mulai bermain

- **Windows** — ekstrak seluruh isi `dist/Astra-Windows-x64.zip` dan buka `Astra-Star-Quest.exe`.
- **Web** — ekstrak `dist/Astra-Web.zip` ke server statis. Gunakan HTTPS atau localhost dengan WebGL 2. Server perlu menyajikan `.wasm` sebagai `application/wasm` dan `.pck` sebagai `application/octet-stream`. Gunakan alamat situs yang sama agar progres lama tetap terbaca.
- **Offline** — pada kunjungan pertama, tunggu sampai muncul “Siap dimainkan offline”. Klik **Mulai bermain** untuk mengaktifkan suara. Gunakan opsi instalasi dari menu browser jika tersedia. Membersihkan data situs dapat menghapus game offline beserta progres. Di HP, gunakan layar mendatar.
- **Godot** — buka `project.godot` di Godot 4.7.2 standar, tunggu impor aset selesai lalu tekan F5. Proyek memakai GDScript, kanvas 512 × 288 dan renderer Compatibility.

## Demo kelas di Dataran Karat

Rute ini dirancang untuk 3–5 menit termasuk penjelasan dan percobaan pemain. Waktu bermain bergantung pada kecepatan membaca dan menjelajah.

| Waktu sasaran | Kegiatan |
|---|---|
| 0.00–0.30 | Saksikan kokpit dan pendaratan darurat. Dengarkan pola sinyal. Pilih **Mulai misi** dan planet pertama. |
| 0.30–1.15 | Lompat ke pijakan, amati hologram pendaratan, lalu buka terminal pertama. Baca penjelasan dan ikuti gelombang cahayanya. |
| 1.15–2.00 | Pindai dekat dinding melayang sebelum checkpoint. Terbang ke dinding dan pindai lagi. Ambil peninggalan di sisi kanan ruangan. |
| 2.00–3.00 | Di terminal kedua, pilih dua nama planet untuk menukar tempatnya. Urutkan mulai dari Matahari dan arahkan antena ke orbit Bumi. |
| 3.00–4.00 | Perhatikan lampu dan bunyi setelah antena pulih. Selesaikan kuis ketiga dan masuk ke kubah. |
| 4.00–5.00 | Pilih **Bersama Bot-O**. Baca catatan misi dan tinjau rapor di peta. |

## Kontrol

| Aksi | Keyboard | Stik PS4 |
|---|---|---|
| Berjalan | A / D atau panah | Stik kiri / D-pad |
| Lompat | W atau ↑ | Silang |
| Terbang | Tahan Spasi | Tahan Kotak |
| Dash | Shift | L1 |
| Interaksi atau pindai | E | Segitiga |
| Jeda | P atau Esc | Options |
| Memilih tombol | Panah dan Enter | D-pad dan Silang |
| Kuis | 1–4 | D-pad dan Silang |

Tombol sentuh muncul saat bermain di perangkat layar sentuh. Atur ukuran, opasitas, dan mode ringan di **Pengaturan → Kontrol dan data**. Mode ringan merender pada resolusi dasar dan mengurangi cahaya serta partikel. Layar penuh dan opsi mengurangi guncangan ada di **Pengaturan**.

Terminal kedua setiap misi adalah eksperimen bernilai. Geser Bulan dengan sentuhan, mouse, panah atau stik pada eksperimen gerhana Matahari. Di kubah terakhir, tangkap tiga bintang, ulangi pola tiga lampu, lalu susun benda langit. Gunakan 1–3 atau pilih tombol jalur dan lampu. Bot-O memberikan 40 oksigen sekali per misi.

## Progres dan hasil belajar

- **Cerita** menyimpan progres saat melewati suar checkpoint, menjawab terminal dan menjeda permainan. Pilih lagi wilayah tersebut di peta untuk melanjutkan dari suar atau titik awal dengan hasil terminal dan kristal yang tersimpan. **Ulangi misi** memulai percobaan baru. Simpanan versi lama tetap dibaca.
- **Buku Astra** menyimpan temuan, fakta dan materi untuk diulas. Eksperimen di terminal dihitung bersama dua kuis. Teka-teki ensiklopedia merupakan latihan terpisah. Bintang diberikan untuk penyelesaian misi, tiga jawaban tepat pada percobaan pertama, dan 14 kristal dalam satu perjalanan.
- **Pencapaian → Kostum** membuka pilihan Aurora setelah misi pertama dan Senja setelah tiga peninggalan. Lihat kembali adegan lewat **Galeri**. Setelah menemukan kelima peninggalan, buka **Kredit** untuk adegan tambahan.
- **Setelah lima misi**, klik tombol mode di atas peta untuk berganti antara Cerita, Bebas tanpa pengurangan oksigen, dan Waktu dengan rekor per wilayah. Bebas dan Waktu tidak mengganti rapor atau checkpoint cerita.
- **Rapor belajar → Sertifikat** menyediakan PNG 1536 × 864 setelah tamat. Nama hanya digunakan secara lokal untuk membuat gambar. Windows menyimpan hasil ke folder Unduhan.
- **Pengaturan → Kontrol dan data** menyediakan ekspor dan impor JSON. Ekspor cadangan dahulu jika ingin menyimpan progres saat ini. Impor meminta konfirmasi sebelum mengganti progres dan pengaturan. Tidak perlu akun.

## Ekspor dan pengujian lokal

Pasang template ekspor Godot 4.7.2 yang sesuai. Jalankan perintah PowerShell berikut dari folder proyek. Jika diperlukan, tambahkan argumen `-Godot` dengan lokasi executable konsol.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/export.ps1
```

Perintah tersebut mengimpor aset, mengekspor kedua platform, menambahkan berkas PWA dan lisensi, lalu membuat dua ZIP di `dist`. Selalu jalankan skrip untuk rilis web agar ikon dan versi cache sesuai. Gunakan `main` untuk kode sumber dan `gh-pages` untuk isi `dist/web` termasuk `.nojekyll`. Ekspor lokal tidak mengunggah berkas ke GitHub.

```powershell
python -m http.server 8000 --bind 127.0.0.1 --directory dist/web
```

Buka [localhost](http://127.0.0.1:8000/). Uji mode offline setelah cache siap. Untuk menjalankan sembilan pengujian dari PowerShell, arahkan `$engine` ke Godot konsol.

```powershell
$engine = "$HOME\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
foreach ($test in Get-ChildItem -LiteralPath tests -Filter '*.gd') {
    & $engine --headless --path . --script "res://tests/$($test.Name)"
    if ($LASTEXITCODE) { throw $test.Name }
}
```

`journey.gd` menjalankan lima misi dengan simpanan sementara. `signal.gd` memeriksa antarmuka, sinyal, proyeksi pendaratan, Perfect Dash, dan kontrol sentuh.
