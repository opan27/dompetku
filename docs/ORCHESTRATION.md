# Orkestrasi pengerjaan — Dompetku

Cara pakai di Claude Code: buka folder project, lalu beri perintah seperti di bagian **Prompt pembuka**.
Agent utama bertindak sebagai **orkestrator**: membaca file ini, membagi task ke subagent di `.claude/agents/`, menjalankan yang bisa paralel, lalu meminta `qa-reviewer` memeriksa sebelum menandai selesai.

## Subagent

| Agent | Tanggung jawab | Boleh menyentuh |
|---|---|---|
| `data-layer` | Skema Drift, migrasi, DAO, repository, aturan bisnis, unit test | `lib/data/`, `test/unit/` |
| `flutter-ui` | Komponen Brutal*, layar, animasi, navigasi, widget test | `lib/core/`, `lib/features/`, `test/widget/` |
| `platform-integrations` | Biometrik, notifikasi lokal, listener notifikasi Android, OCR, backup/export, setting Android/iOS | `lib/services/`, `android/`, `ios/` |
| `qa-reviewer` | Review kode, jalankan analyze + test, cek kriteria terima PRD & aturan keras CLAUDE.md | baca semua, hanya menulis laporan |

**Aturan orkestrasi**
- Satu task = satu subagent = satu commit (`feat(<area>): <ringkas> [T-xx]`).
- Task di kolom "Paralel dengan" boleh dijalankan bersamaan karena menyentuh folder berbeda.
- Kontrak antar-agent: `data-layer` menyediakan provider Riverpod; `flutter-ui` hanya mengonsumsi provider, tidak menulis query sendiri.
- Setiap akhir fase: jalankan `qa-reviewer` untuk seluruh fase, perbaiki temuannya, baru lanjut fase berikutnya.

---

## M0 — Fondasi

| ID | Task | Agent | Bergantung | Paralel dengan |
|---|---|---|---|---|
| T-01 | Pecah `theme.dart` jadi token + `core/widgets/`: BrutalBox, BrutalButton, BrutalChip, BrutalTabs, BrutalToggle, BrutalProgress, BrutalTextField, Keypad, SpeechBubble, BrutalBottomNav | flutter-ui | — | T-03 |
| T-02 | Halaman galeri komponen (`/dev/gallery`, hanya mode debug) + widget test tiap komponen | flutter-ui | T-01 | T-03, T-04 |
| T-03 | Migrasi DB v2: `goal_deposits`, `debt_payments`, `recurring_bills`, `settings` + index (`date`, `walletId`, `categoryId`) + test migrasi | data-layer | — | T-01 |
| T-04 | Repository + provider: wallets, transactions, categories, budgets, goals, debts, settings | data-layer | T-03 | T-02 |
| T-05 | Unit test aturan bisnis PRD §5 (saldo, transfer, status budget, sisa per hari, streak) | data-layer | T-04 | T-02 |
| T-06 | `DompiMascot(mood)` pakai `assets/dompi/*.svg` (happy, wave, celebrate, panic) + animasi bob/pop | flutter-ui | T-01 | T-03–T-05 |
| [ ] | **QA M0** | qa-reviewer | T-01–T-06 | — |

## M1 — MVP harian

| ID | Task | Agent | Bergantung | Paralel dengan |
|---|---|---|---|---|
| T-10 | Layar PIN: buat (2× konfirmasi) & buka, kunci 30 dtk setelah 5× salah, auto-lock 60 dtk di background | flutter-ui | M0 | T-11 |
| T-11 | Service biometrik + simpan preferensi di `settings` | platform-integrations | M0 | T-10 |
| T-12 | Beranda sesuai PRD §6.3 (count-up saldo, sembunyikan saldo, kartu peringatan budget, transaksi terakhir) | flutter-ui | T-04 | T-15 |
| T-13 | Catat transaksi: tipe, keypad, kategori, transfer antar dompet, tanggal, edit & hapus + Urungkan | flutter-ui | T-04 | T-15 |
| T-14 | Riwayat: cari, filter, grup per hari, lazy load, geser hapus | flutter-ui | T-13 | T-15 |
| T-15 | Backup & pulihkan file `.sqlite` (opsional password) via share sheet + impor | platform-integrations | T-04 | T-12–T-14 |
| T-16 | Dompet: daftar, tambah/edit, arsipkan, aksi per kartu | flutter-ui | T-04 | T-15 |
| T-17 | Kelola kategori (tambah/edit/urutkan, ikon + warna) | flutter-ui | T-04 | T-16 |
| [x] | **QA M1** + build APK uji coba — LULUS 2026-12-09 (0 Blocker/Major, 7 Minor + 2 Nit tercatat) | qa-reviewer | T-10–T-17 | — |

## M2 — Kontrol

| ID | Task | Agent | Bergantung | Paralel dengan |
|---|---|---|---|---|
| T-20 | Query statistik: total per bulan (6 bulan), per kategori, delta %, hari paling boros | data-layer | M1 | T-22 |
| T-21 | Layar Statistik (grafik batang interaktif, kategori teratas, balon insight) | flutter-ui | T-20 | T-23 |
| T-22 | Logika budget & target: salin budget bulan lalu, setoran target, status | data-layer | M1 | T-20 |
| T-23 | Layar Budget & Target (tab, Dompi panic/celebrate) | flutter-ui | T-22 | T-21 |
| T-24 | Layar Tersimpan (konfeti, streak, auto-kembali 4 dtk) | flutter-ui | T-13 | T-21 |
| T-25 | Intro + langkah nama panggilan (hanya saat pertama kali) | flutter-ui | T-10 | T-21 |
| T-26 | Ganti Dompi SVG → Rive (state machine mood) — opsional, boleh ditunda ke M4 | flutter-ui | T-06 | semua |
| [x] | **QA M2** — LULUS 2026-12-10 (T-26 Rive ditunda; Q2-1..Q2-10 & Q2-13 diperbaiki; backlog M3: Q2-12 snackbar hapus setoran tertutup sheet, Q2-11 batas teks 1.3) | qa-reviewer | T-20–T-25 | — |

## M3 — Pintar

Keputusan 10 Des 2026 (PRD v1.1): periode budget 3 mode (§5), dompet paylater (§5, §6.8), catat otomatis dari notifikasi (§7.1). Dependency disetujui: url_launcher, flutter_local_notifications, timezone, google_mlkit_text_recognition, image_picker, excel, pdf. Listener notifikasi & daftar aplikasi ditulis sendiri di Kotlin.

| ID | Task | Agent | Bergantung | Paralel dengan |
|---|---|---|---|---|
| T-37 | Periode budget (3 mode, default gaji): resolver periode, budget/sisa per hari/ringkasan Beranda/statistik per periode, label periode, pengaturan | data-layer → flutter-ui | M2 | T-30 |
| T-38 | Paylater: migrasi DB v4 (`wallets.kind` paylater, `credit_limit`, `due_day`, tabel `notif_sources`/`notif_drafts`/`notif_records`), saldo non-paylater, utang paylater, uang bebas, sisa limit, template; UI Dompet & Beranda | data-layer → flutter-ui | M2 | T-31 |
| T-30 | Utang & piutang: data (cicilan) + layar + "Ingatkan via WA" | data-layer → flutter-ui | M2 | T-31 |
| T-31 | Tagihan rutin + pengingat lokal (H-3 & hari H) untuk tagihan rutin, utang, dan jatuh tempo paylater | platform-integrations → flutter-ui | M2, T-38 | T-30 |
| T-32 | Scan struk (ML Kit on-device) → isi form Catat | platform-integrations → flutter-ui | M2 | T-30 |
| T-33 | Listener notifikasi Android (Kotlin): izin, pilih aplikasi terpasang + petakan ke dompet, parser umum (+ fixture myBCA & SeaBank), draft, mode "Rekam notifikasi" + export .txt | platform-integrations | T-38 | T-30 |
| T-34 | Kartu konfirmasi catat otomatis + tebak kategori dari lawan transaksi (+ saran "Gaji") | flutter-ui | T-33 | T-32 |
| T-35 | Export Excel/CSV/PDF rentang tanggal | platform-integrations → flutter-ui | M2 | T-30 |
| T-36 | Layar Akun lengkap (semua sakelar & menu PRD §6.11, termasuk periode budget & catat otomatis) | flutter-ui | T-31–T-35, T-37 | — |
| [x] | **QA M3** — LULUS 2026-12-11 (Q3-1..Q3-3, Q3-5, Q3-6 + Q3-7, Q3-12, Q3-14 diperbaiki; Q3-9 PRD dikoreksi; sisa di docs/BACKLOG.md) | qa-reviewer | T-30–T-38 | — |

### Penutupan M3 — flavor Android (keputusan 11 Des 2026, PRD §7.2)

| Status | Task | Agent | Bergantung | Paralel dengan |
|---|---|---|---|---|
| [x] | T-39a Flavor `lite` (default) & `full`, applicationId sama; manifest lite tanpa listener & izin sensitif; Share Sheet native; layanan clipboard + parser teks → draft | platform-integrations | QA M3 | T-39b |
| [x] | T-39b Lite: sembunyikan Catat otomatis; kartu "Catat transaksi ini?" di root; tombol "Tempel dari notifikasi" di Catat | flutter-ui | QA M3 | T-39a |
| [ ] | **QA T-39** + build `flutter build apk --flavor lite --release --split-per-abi` | qa-reviewer | T-39a, T-39b | — |

## M4 — Poles

| ID | Task | Agent | Bergantung |
|---|---|---|---|
| T-40 | Audit animasi & transisi antar layar | flutter-ui | M3 |
| T-41 | Mode gelap (token gelap, tetap bergaris tebal) | flutter-ui | M3 |
| T-42 | Aksesibilitas: Semantics, kontras, font 1.3× | flutter-ui | M3 |
| T-43 | Performa: seed 10.000 transaksi, ukur query & scroll | data-layer | M3 |
| T-44 | Build iOS via Codemagic (tanpa codesign) + panduan Sideloadly | platform-integrations | M3 |
| [ ] | **QA akhir** + APK rilis pribadi | qa-reviewer | T-40–T-44 |

---

## Prompt pembuka (salin ke Claude Code)

**Mulai fase:**
```
Baca CLAUDE.md, docs/PRD.md, dan docs/ORCHESTRATION.md.
Kerjakan fase M0. Bertindaklah sebagai orkestrator: delegasikan tiap task ke subagent yang tertulis,
jalankan task yang boleh paralel secara bersamaan, commit per task, lalu jalankan qa-reviewer untuk M0.
Laporkan ringkasan dan temuan QA sebelum lanjut ke M1.
```

**Satu task saja:**
```
Kerjakan T-13 dari docs/ORCHESTRATION.md pakai subagent flutter-ui. Patuhi kriteria terima PRD §6.4.
```

**Perbaikan dari QA:**
```
Ambil temuan qa-reviewer terakhir, perbaiki semuanya lewat subagent yang sesuai, lalu jalankan qa-reviewer lagi.
```
