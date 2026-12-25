# PRD — Dompetku

> Aplikasi pencatat keuangan pribadi, 100% offline, bergaya kartun tebal (neo-brutalism) dengan maskot **Dompi**.

| | |
|---|---|
| Pemilik | Ipin |
| Versi dokumen | 1.1 — 10 Des 2026 (keputusan periode budget, paylater, catat otomatis) |
| Status | Siap dikerjakan |
| Platform | Android (utama), iOS (opsional, sideload) |
| Distribusi | Pribadi — APK dipasang manual, **tidak** rilis ke Play Store / App Store |
| Referensi desain | `docs/DESIGN.md` + `docs/design/*.html` (12 layar) + `assets/dompi/*.svg` |

---

## 1. Latar belakang & tujuan

Aplikasi keuangan yang ada di pasaran butuh login online, menyimpan data di server, dan tampilannya membosankan. Dompetku dibuat untuk dipakai sendiri: data tidak pernah keluar dari HP, mencatat cepat, dan menyenangkan dibuka setiap hari.

**Tujuan**
1. Mencatat pemasukan, pengeluaran, dan transfer dalam **≤ 5 detik** per transaksi.
2. Selalu tahu total saldo dan saldo per dompet (Cash, bank, e-wallet).
3. Mengontrol pengeluaran lewat budget per kategori dan target tabungan.
4. Mencatat utang-piutang beserta jatuh temponya.
5. Tampilan kartun yang konsisten dengan desain dan terasa "hidup" (animasi + maskot).

**Bukan tujuan (non-goals)**
- Tidak ada server, akun online, sinkronisasi cloud, atau login Firebase.
- Tidak ada fitur multi-user, berbagi data, atau rilis publik.
- Tidak terhubung ke API bank / e-wallet.
- Tidak ada iklan, analytics, atau crash reporting online.

## 2. Pengguna

Satu pengguna: pemilik HP. Mahasiswa yang juga bekerja, punya beberapa dompet (Cash, BCA, GoPay, Dana), pengeluaran harian kecil-kecil (makan, transport, kuota, nongkrong), plus tagihan rutin (kos, langganan).

## 3. Batasan teknis

| Hal | Keputusan |
|---|---|
| Framework | Flutter (Dart ≥ 3.4), satu kode untuk Android + iOS |
| Database | Drift (SQLite) lokal |
| State management | Riverpod 2 |
| Navigasi | go_router |
| Keamanan | PIN 6 digit (hash SHA-256 + salt di `flutter_secure_storage`) + biometrik (`local_auth`) |
| Grafik | fl_chart |
| Animasi | flutter_animate; maskot Dompi pakai **Rive** (fallback: SVG statis per ekspresi) |
| Font | Lexend (aset lokal, bukan unduhan online) |
| Jaringan | **Tidak boleh ada request jaringan sama sekali.** Jangan tambah package yang butuh internet. |
| Mesin dev | Windows, tanpa macOS. iOS dibuild via Codemagic + Sideloadly (opsional) |
| Min Android | API 23 |

Starter project sudah ada: tema, skema database, layar PIN, Beranda, dan Catat transaksi (lihat `README.md`).

## 4. Sistem desain

### 4.1 Prinsip visual
- Semua elemen interaktif & kartu: **garis hitam 2.5–3 px**, **bayangan keras tanpa blur** (offset 3–6 px, warna `#111111`).
- Tombol **"kepencet"**: saat ditekan, bergeser sebesar offset bayangan dan bayangannya hilang.
- Sudut membulat besar (14–24 px). Pill untuk chip/badge.
- Latar krem kehijauan, kartu putih/pastel, satu aksen utama hijau, aksen kedua kuning.
- Bahasa: Indonesia santai ("Yuk", "Waduh!", "Gas terus!").

### 4.2 Token warna
| Token | Hex | Pakai untuk |
|---|---|---|
| ink | `#111111` | teks, garis, bayangan |
| bg | `#F3F7EA` | latar layar |
| green | `#12892C` | tombol utama, aksen, teks positif |
| greenLight | `#2DC653` | badan Dompi, progress "aman" |
| yellow | `#FFE14D` | kartu saldo, item terpilih, highlight |
| mint `#C9F2D0` · peach `#FFDCC7` · sky `#CFE6FF` · lilac `#E4DBFF` · pink `#FFD1E1` · butter `#FFF1A8` | | warna kategori/dompet |
| red | `#FF6B6B` | budget jebol, angka error |
| orange | `#FF9F43` | budget ≥ 80% |

### 4.3 Tipografi (Lexend)
| Gaya | Ukuran / berat |
|---|---|
| Display (judul intro, angka besar) | 40–48 / 900, letter-spacing −1 s.d. −2 |
| Judul layar | 22–24 / 900 |
| Angka saldo | 32–38 / 900 |
| Judul seksi | 16–18 / 900 |
| Body | 15 / 600–800 |
| Caption | 12–13 / 600 |

### 4.4 Komponen inti (wajib dibuat reusable di `lib/core/widgets/`)
`BrutalBox`, `BrutalButton`, `BrutalChip` (pill), `BrutalTabs` (segmented 2–3 opsi), `BrutalToggle` (sakelar bergaris), `BrutalProgress` (bar bergaris tebal, warna per status, opsi motif strip), `BrutalTextField`, `Keypad` (angka + `000` + hapus), `CategoryTile`, `WalletCard`, `TxRow`, `SpeechBubble`, `DompiMascot(mood)`, `BrutalBottomNav` (5 slot, tengah tombol + hijau yang menonjol).

### 4.5 Maskot Dompi
Dompet hijau bermata besar, pipi merah muda, memegang koin kuning. Ekspresi:

| Mood | Kapan muncul |
|---|---|
| `happy` | default, beranda, target |
| `wave` | layar masuk |
| `celebrate` | PIN berhasil dibuat, transaksi tersimpan, target tercapai |
| `panic` | ada budget jebol / saldo dompet minus |
| `sleepy` (P2) | belum mencatat hari ini setelah jam 21.00 |

Animasi: melayang pelan (bob) terus-menerus; pop-in saat muncul.

## 5. Model data

Sudah diimplementasikan di `lib/data/database.dart`.

| Tabel | Kolom penting |
|---|---|
| `wallets` | id, name, kind (cash/bank/ewallet/**paylater**), initialBalance, color, archived, **creditLimit** (int, opsional, khusus paylater), **dueDay** (1–28, tanggal jatuh tempo tagihan, khusus paylater) |
| `categories` | id, name, type (expense/income), icon, color |
| `transactions` | id, type (expense/income/transfer), amount (int rupiah, selalu > 0), walletId, toWalletId (transfer), categoryId (null untuk transfer), note, date, source (manual/auto/ocr), createdAt |
| `budgets` | id, categoryId, month (`yyyy-MM`), limitAmount — unik per (kategori, bulan) |
| `goals` | id, name, target, saved, deadline |
| `debts` | id, person, direction (theyOweMe/iOwe), amount, paid, note, dueDate |

**Tambahan yang perlu dibuat (migrasi schemaVersion 2):**
- `goal_deposits` (id, goalId, amount, date) — riwayat setoran target.
- `debt_payments` (id, debtId, amount, date) — riwayat cicilan utang.
- `recurring_bills` (id, name, amount, categoryId, walletId, dayOfMonth, active) — tagihan rutin.
- `settings` (key, value) — preferensi: bioEnabled, autoCaptureEnabled, billReminderEnabled, theme, streak.

**Tambahan migrasi schemaVersion 4 (M3):**
- `wallets.kind` dapat nilai baru `paylater`; kolom baru `credit_limit` (nullable, > 0) dan `due_day` (nullable, CHECK 1–28).
- `notif_sources` (packageName PK, appLabel, walletId → wallets null-able, enabled) — aplikasi yang notifikasinya dibaca + pemetaan ke dompet.
- `notif_drafts` (id, packageName, title, body, postedAt, type expense/income, amount, counterparty, walletId, categoryId tebakan, status pending/saved/dismissed, txId, dedupeKey unik) — hasil parse notifikasi, menunggu konfirmasi.
- `notif_records` (id, packageName, title, body, postedAt) — rekaman teks mentah (mode "Rekam notifikasi"), hanya di HP.
- Settings baru: `budgetPeriodMode` (`fixedDay` / `lastWorkday` / `salary`, default `salary`), `budgetPeriodDay` (1–28, untuk `fixedDay`), `notifRecordEnabled`.

### Aturan bisnis
- **Uang selalu integer rupiah.** Tidak ada double/float.
- **Saldo dompet** = initialBalance + Σ income − Σ expense − Σ transfer keluar + Σ transfer masuk.
- **Total saldo** (Beranda "Saldo") = Σ saldo dompet **non-paylater** yang tidak diarsipkan.
- **Utang paylater** = Σ (−saldo) dompet paylater aktif yang saldonya minus. **Uang bebas** = Total saldo − Utang paylater. **Sisa limit** (per dompet paylater yang limitnya diisi) = creditLimit − utang dompet itu (minimum 0).
- **Status budget** per kategori per **periode**: `aman` (< 80%), `hati-hati` (80–100%), `jebol` (> 100%).
- **Sisa per hari** = (limit − terpakai) ÷ sisa hari di periode berjalan, termasuk hari ini (dibulatkan ke bawah, minimum 0).

### Periode budget
Semua perhitungan budget, "sisa per hari", ringkasan masuk/keluar Beranda, dan statistik bulanan memakai **periode**, bukan bulan kalender. Pilihan di Akun (3 mode):
1. **Tanggal tetap** (1–28): periode mulai tanggal D tiap bulan, berakhir sehari sebelum tanggal D bulan berikutnya.
2. **Akhir bulan**: mulai di hari kerja terakhir bulan sebelumnya (Senin–Jumat; jika tanggal terakhir jatuh Sabtu/Minggu, maju ke Jumat sebelumnya), berakhir sehari sebelum hari kerja terakhir bulan ini.
3. **Otomatis saat gaji masuk (DEFAULT)**: periode untuk bulan M dimulai pada pemasukan pertama berkategori "Gaji" (manual atau dari notifikasi) di rentang tanggal 25 bulan M−1 s.d. tanggal 3 bulan M. Jika sampai tanggal 3 bulan M belum ada gaji tercatat, periode dimulai tanggal 1 bulan M (cadangan). Selama tanggal 1–3 belum ada gaji, periode sebelumnya masih berjalan. Akhir periode berjalan diperkirakan = sehari sebelum hari kerja terakhir bulan M (dipakai untuk "sisa per hari") dan menyesuaikan otomatis saat gaji berikutnya tercatat.

Aturan tambahan:
- Setiap periode punya **bulan kunci** `yyyy-MM` (bulan yang memuat tanggal mulai + 15 hari); limit budget di tabel `budgets` disimpan per bulan kunci ini.
- Label periode ditampilkan di Beranda, Budget, dan Statistik, mis. **"Periode 28 Nov – 30 Des"** (akhir yang masih perkiraan diberi tanda "±" di depan tanggal akhir pada layar Budget).
- Libur nasional tidak dideteksi (offline). Mode 3 hanya mengenali gaji di jendela tanggal 25 bulan M−1 s.d. tanggal 3 bulan M; gaji yang maju **sebelum tanggal 25** (mis. 23–24 Des karena Natal, atau sebelum Lebaran) tidak memulai periode baru — periode berjalan sampai akhir bulan dan bulan berikutnya mulai dari cadangan tanggal 1. User yang sering mengalami ini bisa memakai mode 1 atau 2. *(Diputuskan 11 Des 2026, Q3-9: jendela tetap mulai tanggal 25.)*
- Kategori "Gaji" dikenali dari nama kategori pemasukan "Gaji" (tanpa beda huruf besar/kecil).

### Paylater
- Dompet jenis `paylater` dipakai untuk SPayLater, GoPayLater, Kredivo, Akulaku, dll. (template siap pilih saat tambah dompet, nama bisa diubah). Saldo awal biasanya 0 atau minus (utang lama).
- **Belanja paylater** = pengeluaran biasa dari dompet paylater → saldonya minus (= utang). Dihitung sebagai pengeluaran di statistik & budget sesuai kategorinya.
- **Bayar tagihan** = transfer dari dompet lain ke dompet paylater. Tidak dihitung pengeluaran (transfer).
- Saldo paylater yang minus **bukan** kondisi "saldo dompet minus" (Dompi tidak panik, tidak ada peringatan saldo minus).
- Pengingat lokal **H-3 dan hari H** tanggal jatuh tempo (`dueDay`) selama dompet itu masih punya utang.
- **Streak** = jumlah hari berturut-turut (sampai hari ini atau kemarin) yang punya ≥ 1 transaksi.
- Transfer tidak dihitung sebagai pengeluaran di statistik.
- Hapus transaksi = hard delete, dengan konfirmasi + snackbar "Urungkan" 5 detik.
- Dompet yang punya transaksi tidak bisa dihapus, hanya diarsipkan.

## 6. Kebutuhan fungsional per layar

Prioritas: **P0** = wajib MVP · **P1** = penting · **P2** = nanti.

### 6.1 Intro (P1)
- Muncul hanya saat pertama kali dibuka (belum ada PIN).
- Badge "ATUR DUIT TANPA PUSING", judul "Duit aman, hidup tenang.", Dompi + balon "Halo! Aku Dompi".
- Tombol "Mulai" → Buat PIN.

### 6.2 Buat PIN / Buka kunci (P0)
- 6 kotak PIN; kotak terisi jadi kuning + titik hitam dengan animasi pop.
- Mode buat: masukkan PIN 2× (buat → konfirmasi). Jika beda: getar + pesan "PIN nggak sama".
- Selesai buat: Dompi `celebrate`, sakelar "Buka pakai sidik jari" (default ON jika perangkat mendukung), tombol "Masuk ke dompetku".
- Mode buka: otomatis minta biometrik jika aktif; tombol sidik jari di keypad.
- 5× salah → kunci 30 detik (hitung mundur).
- Aplikasi terkunci lagi jika di background > 60 detik.
- **Kriteria terima:** PIN tidak pernah disimpan dalam bentuk teks biasa; biometrik gagal → bisa pakai PIN.

### 6.3 Beranda (P0)
- Header: logo "dompetku", tombol notifikasi (badge jumlah pengingat + draft catat otomatis), avatar inisial.
- Kartu saldo kuning: total saldo **non-paylater** (angka naik/count-up saat muncul), tombol mata untuk sembunyikan (disimpan di settings), chip "▲ masuk periode ini" dan "▼ keluar periode ini", label periode ("Periode 28 Nov – 30 Des"). Dompi mengintip di pojok (mood sesuai kondisi).
- Jika ada dompet paylater berutang: baris terpisah "Utang paylater Rp …" dan "Uang bebas Rp …" (= saldo − utang paylater), plus "Sisa limit Rp …" jika limit diisi. Ikut disembunyikan oleh tombol mata.
- Kartu konfirmasi catat otomatis (Android): draft dari notifikasi tampil sebagai kartu "Pemasukan Rp 150.000 dari GOOGLE IRELAND LTD — Gaji?" dengan tombol **Simpan** (1 ketukan), **Ubah** (nominal/kategori/dompet), dan **Abaikan**.
- 4 tombol cepat: Catat, Scan struk (P1), Transfer, Target.
- Kartu peringatan budget: tampilkan kategori dengan status terburuk + progress + kalimat saran. Sembunyikan jika semua aman.
- Transaksi terakhir (5) + "Lihat semua" → Riwayat.
- Bottom nav: Beranda · Statistik · [+] · Target · Akun.
- **Kriteria terima:** saldo berubah realtime setelah transaksi disimpan tanpa refresh manual.

### 6.4 Catat transaksi (P0)
- Tab Keluar / Masuk / Transfer.
- Nominal besar + keypad (1–9, 000, 0, hapus), maks 11 digit.
- Kategori: baris tile horizontal (ikon + nama), terpilih = kuning + terangkat. Kategori yang muncul sesuai tipe.
- Transfer: pilih dompet asal + tujuan (tidak boleh sama), tanpa kategori.
- Pilih dompet (pill), catatan opsional, tanggal & jam (default sekarang, bisa diubah).
- Tombol scan struk (P1) dan tombol **"Tempel dari notifikasi"** (§7.2) di kartu nominal.
- Simpan → layar Tersimpan.
- Edit transaksi: layar yang sama, terisi data lama, tombol Hapus.
- **Kriteria terima:** tombol Simpan nonaktif jika nominal 0 atau dompet belum dipilih; transaksi tersimpan ≤ 5 detik dari layar dibuka.

### 6.5 Tersimpan (P1)
- Latar kuning, konfeti jatuh, Dompi `celebrate`, judul "Tersimpan!".
- Ringkasan transaksi, status budget kategorinya (bar), streak 7 kotak.
- Tombol "Catat lagi" dan "Ke beranda". Otomatis kembali ke beranda setelah 4 detik jika tidak disentuh.

### 6.6 Statistik (P0)
- Pilih tahun / bulan (= periode budget dengan bulan kunci itu; label periode tampil di kartu ringkasan).
- Kartu ringkasan: total keluar bulan terpilih + chip % naik/turun dari bulan sebelumnya.
- Grafik batang 6 bulan terakhir; tap batang → ganti bulan terpilih, tooltip nilai.
- "Paling banyak buat": 3–5 kategori teratas dengan progress bar + nominal.
- Balon Dompi berisi insight otomatis (P1), contoh: hari paling boros, kategori yang naik paling tajam.
- (P2) Kalender jajan bulanan (heatmap per hari).

### 6.7 Riwayat (P0)
- Cari (catatan, kategori, dompet).
- Filter chip: Semua / Keluar / Masuk / Auto.
- Dikelompokkan per hari, dengan total bersih per hari.
- Label "AUTO" untuk transaksi dari notifikasi, "OCR" dari scan struk.
- Tap baris → edit; geser → hapus (dengan Urungkan).
- Tombol export (P1) → Excel/CSV rentang tanggal.
- Pagination / lazy load untuk > 500 transaksi.
- Mutasi utang/piutang yang memakai dompet (v6) tampil sebagai baris netral ("Dipinjamkan ke Andi", "Pinjam dari Andi", "Andi bayar", "Bayar utang ke Andi"): nominal bertanda tapi warna netral, tidak masuk total bersih harian, tidak bisa digeser-hapus (tap → struk asal / layar Utang). Hanya muncul di chip Semua.

### 6.8 Dompet (P0)
- Total semua dompet di header.
- Kartu per dompet (warna pastel); tap → terangkat dan muncul aksi Top up / Transfer / Riwayat.
- Tambah / edit dompet: nama, jenis (Cash / Bank / E-wallet / **Paylater**), saldo awal, warna.
- Jenis Paylater: kolom tambahan limit kredit (opsional) dan tanggal jatuh tempo tagihan (1–28); template siap pilih SPayLater, GoPayLater, Kredivo, Akulaku. Kartu paylater menampilkan "Utang Rp …", sisa limit, dan jatuh tempo; aksi "Bayar tagihan" = Catat transfer ke dompet ini.
- Arsipkan dompet.

### 6.9 Budget & Target (P0 budget, P1 target)
- Tab Budget / Target.
- **Budget:** daftar kategori periode berjalan (label "Periode 28 Nov – 30 Des · sisa N hari"), progress per status (hijau/oranye/merah), chip AMAN / % / JEBOL, "Rp terpakai dari Rp limit". Atur limit per kategori. Opsi "salin dari bulan lalu". Dompi `panic` + balon jika ada yang jebol.
- **Target:** kartu per target (nama, %, bar bergaris, Rp terkumpul / target, tenggat), tombol "+ Tabung" (catat setoran; opsional kurangi saldo dompet sebagai transfer ke "Celengan"). Target 100% → Dompi `celebrate`.

### 6.10 Utang & piutang (P1)
- Ringkasan: "Orang utang ke kamu" dan "Kamu utang".
- Tab Piutang / Utang, kartu per orang: avatar inisial, catatan, nominal sisa, chip jatuh tempo (merah muda jika ≤ 3 hari), progress cicilan.
- Aksi: catat cicilan, tandai lunas, "Ingatkan via WA" (membuka WhatsApp dengan pesan teks siap kirim lewat `url_launcher`; tidak butuh internet dari aplikasi).
- **Dompet (v6, opsional):** form utang/piutang & cicilan punya pilihan dompet ("Tidak dari dompet" = perilaku lama). Kalau dipilih: piutang dibuat → saldo berkurang, piutang dibayar → bertambah, utang dibuat → bertambah, utang dibayar → berkurang. Mutasi ini **bukan** pemasukan/pengeluaran (tidak masuk Statistik, Budget, total bulan ini). Tandai lunas memakai dompet utangnya. Piutang dari scan struk otomatis memakai dompet struk. Data lama (sebelum v6) tanpa dompet; saldo tidak diubah retroaktif.
- **Arah terkunci:** arah (piutang/utang) di form ubah tidak bisa diganti kalau utangnya memakai dompet atau sudah ada cicilan; tampilkan teks kecil "Hapus lalu buat ulang kalau salah arah".

### 6.11 Akun & pengaturan (P0 sebagian)
- Kartu profil kuning: nama panggilan, streak, jumlah dompet, Dompi.
- Otomatis: Catat otomatis dari notifikasi (P1, Android), Pengingat tagihan (P1), **Periode budget** (3 mode, lihat §5).
- Layar Catat otomatis (Android): izin akses notifikasi, pilih aplikasi dari daftar aplikasi terpasang, petakan tiap aplikasi ke dompet, sakelar "Rekam notifikasi", export rekaman ke `.txt`, hapus rekaman.
- Keamanan & tampilan: Kunci sidik jari, Ubah PIN, Mode gelap (P2).
- Data: Backup & pulihkan (P0), Export Excel/PDF (P1), Kelola kategori (P0), Tagihan rutin (P1).
- "Hapus semua data" dengan konfirmasi ketik `HAPUS`.

### 6.12 Masuk / Daftar
**Dihapus dari scope** — aplikasi tanpa akun online. Ganti dengan langkah "Nama panggilan" di onboarding setelah Intro.

## 7. Fitur pintar

| Fitur | Prioritas | Catatan |
|---|---|---|
| Catat otomatis dari notifikasi | P1 | **Android, flavor `full` saja.** Lihat §7.1 dan §7.2. |
| Catat cepat dari teks (clipboard, Tempel, Share) | P1 | Semua build Android; pengganti catat otomatis di flavor `lite`. Lihat §7.2. |
| Scan struk (OCR) | P1 | `google_mlkit_text_recognition` (on-device). Ambil total & nama toko, isi form Catat. |
| Pengingat tagihan | P1 | `flutter_local_notifications`, H-3 dan hari H, dari `recurring_bills`, `debts.dueDate`, dan `wallets.dueDay` (paylater berutang). |
| Insight Dompi | P1 | Aturan sederhana di lokal (bukan AI online). |
| Backup & pulihkan | P0 | Export file `.sqlite` (opsional terenkripsi dengan password) via `share_plus`; impor dari file. |
| Export Excel/PDF | P1 | Rentang tanggal, per transaksi + ringkasan kategori. |

### 7.1 Catat otomatis dari notifikasi (Android)
- **Listener** `NotificationListenerService` ditulis sendiri (Kotlin, tanpa plugin). Hanya membaca notifikasi dari aplikasi yang dipilih user; aplikasi lain diabaikan tanpa disimpan.
- **Pilih aplikasi** dari daftar aplikasi terpasang (yang punya ikon peluncur), lalu **petakan ke dompet** (mis. myBCA → BCA, SeaBank → SeaBank, Shopee → SPayLater).
- **Parser umum** (file terpisah, test fixture):
  - Nominal: `Rp 25.000`, `Rp25.000`, `IDR 100,000.00`, `IDR 100.000` (desimal ,00/.00 dibuang; hasil int rupiah).
  - Jenis dari kata kunci — masuk: "pemasukan", "diterima", "transfer masuk", "menerima"; keluar: "pembayaran", "berhasil bayar", "transfer ke", "pembelian", "paylater". Judul notifikasi ikut diperiksa.
  - Lawan transaksi: teks setelah kata "dari" / "ke" / "di", berhenti di " pada ", tanggal, titik akhir kalimat, atau akhir teks.
  - Parser khusus per aplikasi boleh ditambah nanti (dari rekaman) dan didahulukan dari parser umum.
- **Fixture wajib:**
  - myBCA, judul "Catatan Finansial": `Pemasukan sebesar IDR 100,000.00 dari A****** P****.` → masuk, 100000, lawan "A****** P****".
  - SeaBank, judul "Transfer Masuk": `Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD pada 23 Jun 2025 10:09` → masuk, 150000, lawan "GOOGLE IRELAND LTD".
- **Hasil selalu draft** → kartu konfirmasi 1 ketukan di Beranda (bisa ubah nominal/kategori/dompet sebelum simpan). Transaksi tersimpan bersumber `auto` (label AUTO) dengan catatan = lawan transaksi.
- **Tebak kategori**: kategori transaksi terakhir dengan lawan transaksi yang sama (tipe sama); jika tidak ada dan pemasukan ≥ Rp 1.000.000 di tanggal ≥ 25 → "Gaji".
- **Notifikasi yang tidak terbaca** (tanpa nominal atau tanpa jenis) **tidak membuat draft maupun transaksi apa pun**. Notifikasi yang sama tidak dibuat draft dua kali (`dedupeKey`). Dua notifikasi dengan isi identik dalam 10 menit (mis. 2× "Pembayaran QRIS Rp5.000 berhasil" di merchant yang sama) sengaja dianggap satu draft — kompromi supaya notifikasi yang dipasang ulang aplikasi tidak dobel; transaksi kedua bisa dicatat manual.
- **Rekam notifikasi** (Pengaturan): menyimpan teks mentah notifikasi dari aplikasi terpilih **hanya di HP** (tabel `notif_records`), bisa di-export ke file `.txt` via share sheet untuk membuat parser khusus, dan bisa dihapus kapan saja.
- Disembunyikan di iOS.

### 7.2 Flavor Android `lite` & `full` (keputusan 11 Des 2026)
Google Play Protect (Enhanced Fraud Protection di Indonesia) memblokir pemasangan sideload aplikasi yang meminta akses notifikasi. Karena itu build Android dibagi dua product flavor dengan **applicationId sama** (`com.taufan.dompetku`, tanpa suffix) supaya data tetap utuh saat berpindah varian:
- **`lite` (DEFAULT, untuk APK sideload):** tanpa `NotificationListenerService`, tanpa `<queries>` daftar aplikasi, tanpa izin sensitif apa pun (akses notifikasi, SMS, aksesibilitas, QUERY_ALL_PACKAGES, INTERNET). Menu "Catat otomatis" disembunyikan. Build: `flutter build apk --flavor lite --release --split-per-abi`.
- **`full`:** sama dengan lite + catat otomatis dari notifikasi (§7.1), untuk instal lewat USB/Play Store.

Pengganti di `lite` (juga tersedia di `full`), memakai parser yang sama dengan §7.1 (termasuk pengabaian teks non-transaksi):
1. **Clipboard:** saat app dibuka / kembali ke depan (setelah buka kunci), kalau clipboard berisi teks yang terbaca sebagai transaksi (nominal Rp/IDR + kata kunci), tampil kartu **"Catat transaksi ini?"** (Simpan / Ubah / Abaikan). Tiap teks hanya ditawarkan sekali.
2. **Tombol "Tempel dari notifikasi"** di layar Catat: baca clipboard, isi jenis, nominal, dan catatan.
3. **Share Sheet:** teks atau screenshot yang dibagikan ke Dompetku diparse (gambar lewat OCR on-device, file sementara dihapus) lalu tampil kartu konfirmasi yang sama.
Hasil 1 dan 3 masuk ke antrean draft yang sama dengan §7.1 (sumber "clipboard"/"Share", dompet dipilih user) dan tetap lewat konfirmasi.

## 8. Kebutuhan non-fungsional
- **Offline total:** tidak ada izin `INTERNET` yang dipakai untuk mengirim data. Audit dependency sebelum ditambah.
- **Performa:** cold start ≤ 2 detik di HP menengah; scroll 60 fps; query beranda ≤ 50 ms untuk 10.000 transaksi (pakai index di `date`, `walletId`, `categoryId`).
- **Keamanan:** PIN di-hash + salt; tampilan aplikasi disamarkan di app switcher (`FLAG_SECURE`, opsional); backup bisa dienkripsi.
- **Aksesibilitas:** target sentuh ≥ 44 px, kontras teks ≥ 4.5:1, semua ikon-tombol punya `Semantics` label, mendukung ukuran font sistem sampai 1.3×.
- **Lokalisasi:** Bahasa Indonesia, format `Rp 1.250.000`, tanggal `8 Des 2026`.
- **Kualitas kode:** `flutter analyze` bersih; unit test untuk semua aturan bisnis di §5; widget test untuk komponen inti.

## 9. Milestone

| Fase | Isi | Selesai jika |
|---|---|---|
| M0 — Fondasi | Komponen inti §4.4, routing, migrasi DB v2, repository + test aturan bisnis | Galeri komponen tampil sesuai desain; semua unit test lulus |
| M1 — MVP harian | PIN, Beranda, Catat, Riwayat, Dompet, Kelola kategori, Backup | Bisa dipakai sehari-hari selama 1 minggu tanpa bug fatal |
| M2 — Kontrol | Statistik, Budget, Target, Tersimpan, Intro, Dompi (Rive) | Semua layar desain kartun selesai kecuali Utang |
| M3 — Pintar | Utang, pengingat, scan struk, catat otomatis notifikasi, export, insight | Fitur P1 lengkap |
| M4 — Poles | Animasi, mode gelap, aksesibilitas, performa, build iOS (opsional) | Checklist §8 terpenuhi |

## 10. Risiko
| Risiko | Mitigasi |
|---|---|
| Data hilang (HP rusak / uninstall) | Backup P0 + pengingat backup bulanan di Akun |
| Format notifikasi bank berubah | Parser per aplikasi di file terpisah + test fixture; transaksi auto selalu lewat konfirmasi |
| Plugin listener notifikasi tidak stabil di beberapa merek HP | Panduan izin + fallback ke catat manual |
| iOS tidak bisa baca notifikasi | Fitur disembunyikan di iOS |
| Rive butuh waktu belajar | Fallback SVG per mood dulu, Rive di M4 |

## 11. Pertanyaan terbuka & keputusan
1. ~~Daftar aplikasi bank/e-wallet yang notifikasinya di-parse?~~ **Diputuskan (10 Des 2026):** user memilih sendiri aplikasinya dari daftar aplikasi terpasang dan memetakannya ke dompet; parser umum dulu + mode "Rekam notifikasi" untuk membuat parser khusus nanti. Fixture awal: myBCA & SeaBank (§7.1).
2. Mata uang selain rupiah perlu? (asumsi: tidak)
3. ~~Awal bulan budget: tanggal 1 atau tanggal gajian?~~ **Diputuskan (10 Des 2026):** pengaturan 3 mode — tanggal tetap (1–28), akhir bulan (hari kerja terakhir), atau otomatis saat gaji masuk (default, cadangan tanggal 1). Lihat §5 "Periode budget".
4. Perlu kategori bertingkat (sub-kategori)? (asumsi: tidak)
5. **Diputuskan (10 Des 2026):** paylater dicatat sebagai dompet jenis `paylater` (saldo minus = utang), bayar tagihan = transfer. Lihat §5 "Paylater".
