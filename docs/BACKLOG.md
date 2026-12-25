# Backlog Dompetku

Temuan opsional ("Sebaiknya") dari QA M3 (11 Des 2026) yang belum dikerjakan.
Q3-1..Q3-3, Q3-5, Q3-6, Q3-7, Q3-12, Q3-14 diperbaiki saat menutup M3, Q3-4 (build rilis + cek manifest) diverifikasi setelah QA; Q3-9 diputuskan (jendela gaji tetap mulai tanggal 25, PRD §5 dikoreksi).

| ID | Area | Ringkasan | Lokasi | Saran |
|----|------|-----------|---------|-------|
| Q3-8 | flutter-ui + data-layer | Notifikasi bank "pembayaran SPayLater/Kredivo" atau transfer antar dompet sendiri selalu jadi draft pengeluaran → belanja paylater bisa terhitung dua kali. | `lib/data/repositories/notif_repository.dart` (`confirmDraft`), `lib/features/home/widgets/draft_edit_sheet.dart` | Bila lawan transaksi cocok dengan nama dompet user (terutama paylater), tampilkan peringatan / tombol "Jadikan transfer ke {dompet}". |
| Q3-10 | dokumen | Teks PRD "bulan kunci = bulan dari tanggal mulai + 15 hari" tidak unik untuk mode tanggal tetap (D=15). Kode memakai D ≤ 15 → bulan M, D ≥ 16 → M−1. | `lib/data/budget_period.dart`, PRD §5 | Perbarui teks PRD agar sesuai kode. |
| Q3-11 | platform-integrations | Hanya satu siklus jatuh tempo dijadwalkan; siklus berikutnya baru terjadwal saat app dibuka lagi. | `lib/services/reminders/reminder_planner.dart`, `recurring_bill_repository.dart` | Jadwalkan 2 siklus ke depan untuk tagihan bulanan & paylater. |
| Q3-13 | flutter-ui | Panduan "Izinkan setelan terbatas" (Android 13+, APK sideload) hanya ada di docs/PENGEMBANGAN.md. | `lib/features/auto_capture/widgets/permission_card.dart` | Tambah satu kalimat petunjuk di kartu izin saat belum diizinkan. |
| Q3-15 | platform-integrations | Listener hanya membaca EXTRA_BIG_TEXT/EXTRA_TEXT; notifikasi InboxStyle (`EXTRA_TEXT_LINES`) / `EXTRA_SUB_TEXT` kehilangan isi. | `DompiNotificationListener.kt` | Gabungkan `EXTRA_TEXT_LINES` bila ada; cek dengan Rekam notifikasi di HP nyata. |
| Q3-16 | flutter-ui | Badge lonceng menghitung utang lewat jatuh tempo tanpa batas waktu. | `lib/features/home/home_drafts_controller.dart` | Batasi "lewat" ≤ 7 hari atau tandai sudah dilihat. |
| Q3-17 | flutter-ui | `dismiss` draft hanya menangkap DataException; error lain tak tertangani. | `lib/features/home/home_drafts_controller.dart` | Tambah `catch (_)` + snackbar santai. |
| Q3-18 | flutter-ui | `https://wa.me/…` membuka browser kalau WhatsApp tak terpasang. | `lib/services/whatsapp_launcher.dart` | Coba `whatsapp://send?text=` dulu, cadangan `wa.me`, gagal → snackbar "WhatsApp nggak ketemu". |
| Q3-19 | data-layer | `exportMaxRows = 0x7fffffff` dan query hitung ada di controller UI. | `lib/features/export/export_controller.dart` | Pindahkan ke repository (`getAllInRange`, `watchCountInRange`). |
| Q3-20 | data-layer | Validasi dompet memakai `watchWallets(includeArchived: true).first`. | `lib/features/wallets/wallets_controller.dart` | Pindahkan validasi ke `WalletRepository` dengan query Future. |
| Q3-21 | flutter-ui | Mode gelap (P2) masih chip SEGERA. | `lib/features/account/widgets/account_groups.dart` | Dikerjakan di M4 T-41. |
| S-1 | platform-integrations | Pola abaikan `jangan berikan` & `gagal` bisa membuang notifikasi transaksi asli ("Transfer masuk … Jangan berikan PIN ke siapa pun"). | `lib/services/notif/parsers/generic_parser.dart` | `jangan berikan` hanya bila ada "kode/OTP"; `gagal` diabaikan bila ada penanda sukses. Verifikasi dengan Rekam notifikasi di HP nyata. |
| S-2 | data-layer | Draft tetap memakai isi notifikasi versi pertama saat notifikasi di-update ("diproses" → "berhasil ke WARUNG X"). | `lib/data/repositories/notif_repository.dart` | Bila draft cocok masih `pending`, perbarui isi, lawan transaksi, tebakan kategori dari versi terbaru. |
| S-3 | platform-integrations | Salinan file di `cache/share_plus` baru disapu saat app dibuka berikutnya. | `lib/services/temp_files.dart`, `lib/main.dart` | Sapu juga saat app kembali ke depan (resumed). |
| S-4 | data-layer | `_sourceExists` men-query DB langsung dari controller. | `lib/features/auto_capture/auto_capture_controller.dart` | Pindahkan ke `NotifRepository.sourceExists()` / `upsertSource(overwrite: false)`. |
| T39-S5 | platform-integrations | "Sekali per teks" clipboard hanya mengingat satu hash (A → B → A menawarkan A lagi). | `lib/services/capture/capture_service.dart` | Simpan ±20 hash terakhir. |
| T39-S7 | data-layer | Di flavor full, notifikasi bank yang sudah jadi draft lalu disalin ke clipboard jadi draft kedua (dedupe per paket). | `lib/data/repositories/notif_repository.dart` | Untuk sumber semu, cek duplikat lintas paket (nominal + isi ternormalisasi). |
| T39-S10 | uji manual | Android 10+ hanya mengizinkan baca clipboard saat app fokus; kalau `resumed` datang sebelum fokus, kartu baru muncul di resume berikutnya. | docs/PENGEMBANGAN.md "Uji manual" | Uji di HP: kembali dari app lain tanpa layar PIN, kartu harus muncul; kalau tidak, tunda cek sampai window focus. |
| T39-N1 | platform-integrations | Gambar share > 4096 px per sisi ditolak, termasuk foto kamera 48–200 MP dari Galeri (pesan "nggak bisa baca"). Screenshot & foto 12 MP lolos. | `ShareReceiverActivity.kt`, `SharePolicy.kt` | Perkecil dengan `inSampleSize` sebelum OCR, bukan ditolak. |
| T39-N2 | platform-integrations | Trik build tanpa `--flavor` (default lite) belum diuji. | `android/app/build.gradle.kts` | Uji sekali `flutter build apk --release` & `flutter run`, atau hapus trik dan wajibkan `--flavor`. |
| T39-N3 | platform-integrations | `SharePolicy.kt` (validasi URI/dimensi share) belum punya unit test JVM. | `android/app/src/main/kotlin/.../capture/SharePolicy.kt` | Tambah JUnit (perlu persetujuan dependency test). |

Dari QA M2 (belum dicek ulang): Q2-12 snackbar hapus setoran tertutup sheet, Q2-11 batas teks 1.3 (lihat T-42).
