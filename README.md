<p align="center">
  <img src="assets/dompi/dompi_wave.svg" alt="Dompi, maskot Dompetku, melambaikan tangan" width="180">
</p>

# Dompetku

Aplikasi catatan keuangan pribadi untuk Android yang **100% offline**. Tampilannya
gaya kartun tebal, ditemani **Dompi** si dompet yang ikut senang waktu kamu nabung
dan panik waktu budget jebol.

**[Download versi terbaru](../../releases/latest)**

## Fitur utama

- **Catat cepat**: pemasukan, pengeluaran, dan transfer antar dompet.
- **Banyak dompet**: Cash, bank, e-wallet, dan paylater dengan saldo masing-masing.
- **Scan struk**: foto struk, barangnya terbaca otomatis langsung di HP, bisa dibagi per orang.
- **Catat dari teks**: salin atau bagikan teks/screenshot bukti transfer ke Dompetku.
- **Budget & target tabungan**: budget per kategori dan progres nabung.
- **Utang & piutang**: cicilan, jatuh tempo, dan pesan pengingat siap kirim ke WhatsApp.
- **Tagihan rutin & pengingat**: diingatkan H-3 dan di hari jatuh tempo.
- **Statistik & riwayat**: lihat uangmu habis ke mana.
- **Export** ke CSV, Excel, atau PDF.
- **PIN & sidik jari**, plus **Backup & pulihkan** (bisa dikunci password).

## Tampilan

Mockup desain dalam bentuk file HTML:

[Intro](docs/design/01-intro.html) ·
[Beranda](docs/design/02-beranda.html) ·
[Catat](docs/design/03-catat.html) ·
[Statistik](docs/design/04-statistik.html) ·
[Buat PIN](docs/design/06-pin.html) ·
[Tersimpan](docs/design/07-tersimpan.html) ·
[Dompet](docs/design/08-dompet.html) ·
[Budget & target](docs/design/09-budget-target.html) ·
[Riwayat](docs/design/10-riwayat.html) ·
[Utang](docs/design/11-utang.html) ·
[Akun](docs/design/12-akun.html) ·
[Review struk](docs/design/13-review-struk.html) ·
[Detail struk](docs/design/14-detail-struk.html)

## Cara install

Butuh Android 6.0 ke atas.

1. Buka halaman [Releases](../../releases/latest) dari HP, lalu download APK-nya:
   - `Dompetku-1.0.0-arm64.apk` untuk kebanyakan HP sekarang.
   - `Dompetku-1.0.0-armv7.apk` untuk HP lama 32-bit (pakai ini kalau yang arm64 nggak bisa dipasang).
2. Buka file APK-nya. Kalau diminta, izinkan **Instal aplikasi tidak dikenal** untuk browser atau file manager yang kamu pakai.
3. Kalau Play Protect memberi peringatan, pilih **Tetap instal**. Peringatan ini bisa muncul karena aplikasinya nggak dipasang dari Play Store.
4. Buka Dompetku, buat PIN, dan mulai catat.

## Penting soal datamu

- **100% offline.** APK rilis nggak punya izin internet.
- **Tanpa akun.** Nggak ada daftar, login, iklan, atau pelacakan.
- **Data hanya ada di HP kamu.** Kalau HP hilang, rusak, atau aplikasinya dihapus, datanya ikut hilang.
- **Rutin backup** lewat **Akun → Backup & pulihkan**, lalu simpan filenya di tempat lain.

## Untuk developer

Dibuat dengan Flutter, Riverpod, dan Drift (SQLite). Cara build, varian `lite`/`full`,
dan catatan platform ada di [docs/PENGEMBANGAN.md](docs/PENGEMBANGAN.md).

## Lisensi

[MIT](LICENSE) © 2026 Muhammad Taufan
