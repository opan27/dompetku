# Upgrade: Scan struk pintar

Baca dulu CLAUDE.md, docs/PRD.md, docs/DESIGN.md.
Ikuti tampilan persis di docs/design/13-review-struk.html dan docs/design/14-detail-struk.html.
Tetap 100% offline: tidak boleh ada package yang memanggil jaringan. ML Kit pakai model on-device (bundled).

Bagi tugas ke subagent:
- platform-integrations: parser struk
- data-layer: skema DB + migrasi
- flutter-ui: layar Review & Detail
- qa-reviewer: review di akhir

## 1. Parser struk (lib/features/receipt/parser/)
- Hasil OCR ML Kit dikelompokkan per baris berdasarkan posisi Y (toleransi = tinggi baris), lalu dipisah: kiri = nama, kanan = harga.
- Format harga Indonesia: "12.900", "12,900", "Rp12.900", "12.900,00". Qty: "2 x 6.500", "2X".
- Ambil: nama toko (1-3 baris teratas, bukan alamat/telepon), tanggal + jam, metode bayar (TUNAI/DEBIT/QRIS/nama bank/e-wallet).
- Ambil juga: daftar item (nama, qty, harga satuan, total baris), SUBTOTAL, DISKON/POTONGAN/HEMAT, PPN/PAJAK/SERVICE, TOTAL.
- Abaikan baris: TUNAI, BAYAR, KEMBALI, NPWP, alamat, nomor telepon, kasir, nomor struk, "terima kasih", dan baris kosong/sampah.
- Setiap item punya confidence. Rendah jika: OCR confidence < 0.8, harga tidak wajar, atau nama < 3 huruf. Item rendah ditandai "CEK" di UI.
- Output: model ParsedReceipt. Kalau gagal total, kembalikan hasil parsial (jangan crash).
- Unit test minimal 6 contoh teks struk: minimarket A, minimarket B, resto + PPN + service, struk dengan diskon per item, struk dengan qty, struk jelek/blur.

## 2. Validasi
- hitung = jumlah item tercentang - diskon + pajak/service.
- Kalau berbeda dari TOTAL struk: tampilkan banner peach "Selisih Rp X dengan total struk" dengan 2 tombol:
  - "Pakai total struk": selisih masuk ke baris penyesuaian
  - "Pakai jumlah item"
- Setelah dipilih, banner berubah jadi mint.
- Tidak boleh simpan selama masih ada selisih yang belum dipilih.

## 3. Layar Review Struk (muncul setelah foto / pilih dari galeri)
- Kartu kuning: toko, tanggal, jam, metode bayar, thumbnail foto (tap = lihat penuh). Semua field bisa diedit.
- Item card:
  - checkbox ikut dicatat
  - nama & harga bisa diedit inline
  - item low-confidence: garis bawah oranye + badge CEK
  - chip kategori: tap untuk ganti berurutan, tahan untuk pilih dari daftar lengkap
  - chip "untuk Saya / <nama orang>" untuk split
- Saran kategori otomatis:
  - kamus kata kunci (susu/roti/mie -> Makan, sabun/tisu/deterjen -> Kebutuhan rumah, dst.)
  - belajar dari koreksi user: simpan nama_item -> kategori, yang terakhir dipakai menang
- Tombol "+ Tambah item" manual.
- Ringkasan: subtotal, diskon, pajak, total dicatat, plus kalimat "Jadi N transaksi per kategori + piutang <nama> Rp X".
- Pilih dompet sumber. Default: dompet yang cocok dengan metode bayar, kalau tidak ada pakai dompet default.
- Tombol "Cuma catat total aja" = mode cepat lama (langsung isi form Catat dengan total).

## 4. Simpan
- Satu struk -> transaksi pengeluaran DIGABUNG PER KATEGORI (bukan per item).
- Diskon & pajak dibagi proporsional ke tiap kategori. Sisa pembulatan masuk ke kategori terbesar. Total harus pas sama dengan total dicatat.
- Item "untuk <orang>" -> bagian proporsionalnya jadi piutang di modul Utang/Piutang yang sudah ada (pilih orang dari kontak piutang yang ada, atau buat baru).
- Semua dalam satu DB transaction.

## 5. Database (Drift, naikkan schemaVersion + migration test)
- receipts: id, merchant, purchased_at, wallet_id, payment_method, subtotal, discount, tax, total, adjustment, photo_path (nullable), raw_text, created_at
- receipt_items: id, receipt_id, name, qty, unit_price, line_total, category_id, person_id (nullable), included, low_confidence
- item_category_memory: normalized_name (PK), category_id, updated_at
- transactions + debts: tambah kolom receipt_id (nullable)
- Backup/restore: ikutkan tabel baru. Foto struk opsional: toggle "Sertakan foto struk" di layar backup, default off.

## 6. Foto struk
- Kompres (sisi terpanjang maks 1600px, JPEG 75%), simpan di app documents/receipts/.
- Hapus file foto kalau struknya dihapus.

## 7. Layar Detail Struk
- Dibuka dari Riwayat: transaksi yang punya receipt_id diberi ikon struk.
- Kartu kertas struk (font mono, bawah bergerigi): item, subtotal, diskon, TOTAL.
- Bagian "Dicatat sebagai": daftar transaksi per kategori + piutang, plus catatan "diskon dibagi proporsional".
- Tombol:
  - Foto: lihat foto struk
  - Ubah: buka Review Struk dengan data tersimpan; simpan ulang = ganti transaksi lama
  - Hapus struk: dialog konfirmasi + Undo 5 detik (pola sama dengan swipe-delete), ikut hapus transaksi & piutang terkait

## 8. Selesai
- Semua test hijau (lama + baru), flutter analyze bersih.
- qa-reviewer cek: pembulatan, migrasi dari DB versi lama, struk gagal dibaca, hapus + undo, tetap offline.
- Build: flutter build apk --flavor lite --release --split-per-abi
- Commit format `type(scope): ringkasan`. JANGAN ada Co-Authored-By atau atribusi Claude/AI apa pun.
- Laporkan: file yang diubah, jumlah test, hasil QA, lokasi APK arm64.
