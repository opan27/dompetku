import 'package:flutter/material.dart';

/// Token desain Dompetku (gaya kartun tebal / neo-brutalism).
/// Sumber nilai: docs/DESIGN.md §1 dan docs/design/*.html.
/// Layar & komponen WAJIB pakai token ini, jangan hardcode.

/// Warna.
abstract final class AppColors {
  static const ink = Color(0xFF111111); // teks, garis, bayangan
  static const bg = Color(0xFFF3F7EA); // latar semua layar
  static const surface = Color(0xFFFFFFFF);
  static const green = Color(0xFF12892C); // tombol utama, angka pemasukan
  static const greenLight = Color(0xFF2DC653); // progress aman, badan Dompi
  static const greenDark = Color(0xFF1E9E42); // tutup dompet Dompi
  static const yellow = Color(0xFFFFE14D); // kartu saldo, item terpilih
  static const mint = Color(0xFFC9F2D0);
  static const peach = Color(0xFFFFDCC7);
  static const sky = Color(0xFFCFE6FF);
  static const lilac = Color(0xFFE4DBFF);
  static const pink = Color(0xFFFFD1E1);
  static const butter = Color(0xFFFFF1A8);
  static const red = Color(0xFFFF6B6B); // budget jebol, badge notifikasi
  static const redText = Color(0xFFB42318); // teks bahaya
  static const orange = Color(0xFFFF9F43); // budget >= 80%
  static const orangeLight = Color(0xFFFFB86B); // strip progress oranye
  static const muted = Color(0xFF3F4A3B); // teks sekunder
  static const divider = Color(0xFFD3D8C8); // garis putus-putus antar baris
  static const track = Color(0xFFE5E7DD); // sakelar mati
  static const decoMint = Color(0xFFCDEFC4); // lingkaran dekor intro
  static const chartPurple = Color(0xFFA78BFA); // progress kategori Kos (statistik)
  static const chartBlue = Color(0xFF60A5FA); // progress kategori Transport (statistik)
  static const onGreen = surface; // teks di atas green (weight >= 800)
  static const decoWhite = Color(0x80FFFFFF); // lingkaran dekor WalletCard (putih 50%)

  // Scan struk pintar (docs/design/13-review-struk.html, 14-detail-struk.html)
  static const itemOff = Color(0xFFEEF0E6); // kartu item yang tidak dicentang
  static const thumbLine = Color(0xFF9AA090); // garis isi gambar mini struk
  static const paper = Color(0xFFFBFAF6); // kertas struk
  static const paperMuted = Color(0xFF5C5A54); // teks sekunder di kertas struk
  static const paperDash = Color(0xFFCFCBC0); // garis putus-putus di kertas struk
  static const scrim = Color(0xE6111111); // latar penampil foto penuh
}

/// Tebal garis.
abstract final class AppStroke {
  static const thick = 3.0; // kartu besar, tombol utama
  static const medium = 2.5; // input, tile, chip besar, kotak PIN
  static const thin = 2.0; // avatar kecil, chip kecil
  static const hairline = 1.5; // badge mini (AUTO)
  static const dashed = 2.0; // pemisah putus-putus antar baris
  static const icon = 2.4; // garis ikon default
  static const grip = 4.0; // titik pegangan geser (ikon grip)
  static const iconBold = 3.0; // ikon tebal (mis. + di tombol tengah nav)
  static const iconMedium = 2.6; // ikon tombol cepat Beranda
  static const lowConfidence = 3.0; // garis bawah oranye harga item "CEK"
}

/// Offset bayangan keras (blur 0, warna ink).
abstract final class AppShadow {
  static const none = 0.0;
  static const s = 2.0; // elemen kecil
  static const m = 3.0; // tombol, tile, input
  static const l = 4.0; // kartu konten
  static const lPlus = 5.0; // kartu nominal, tombol utama
  static const xl = 6.0; // kartu hero

  /// Geser elemen terpilih ke kiri-atas.
  static const liftOffset = Offset(-2, -2);

  /// Bayangan keras tanpa blur.
  static List<BoxShadow> hard(double offset, {Color color = AppColors.ink}) =>
      offset <= 0
          ? const []
          : [BoxShadow(color: color, offset: Offset(offset, offset), blurRadius: 0)];
}

/// Radius sudut.
abstract final class AppRadius {
  static const badgeMini = 6.0; // badge AUTO
  static const pinBox = 12.0;
  static const txIcon = 12.0; // kotak inisial TxRow
  static const walletAction = 12.0; // tombol aksi WalletCard
  static const tile = 14.0;
  static const button = 16.0;
  static const bubble = 18.0;
  static const bubbleTail = 4.0;
  static const categoryTile = 18.0;
  static const navCenter = 20.0;
  static const card = 20.0;
  static const cardLarge = 22.0;
  static const hero = 24.0;
  static const pill = 999.0;
  static const quickAction = 18.0; // tombol cepat Beranda
  static const dashedButton = 18.0; // tombol garis putus "Tambah dompet"
  static const sheet = 24.0; // sudut atas bottom sheet
  static const streakBox = 6.0; // kotak streak (Tersimpan)
  static const confettiSquare = 2.0; // sudut konfeti kotak (Tersimpan)

  // Statistik (docs/design/04-statistik.html)
  static const statsBarTop = 10.0; // sudut atas batang grafik
  static const statsBarBottom = 4.0; // sudut bawah batang grafik
  static const statsTip = 8.0; // label nilai di atas batang terpilih

  // Akun (docs/design/12-akun.html)
  static const profileAvatar = 18.0; // kotak inisial kartu profil

  // Scan struk (docs/design/13-review-struk.html)
  static const receiptThumb = 8.0; // gambar mini struk di kartu kuning
  static const receiptCheck = 8.0; // kotak centang item
  static const receiptBannerButton = 10.0; // tombol di banner selisih
}

/// Jarak & padding.
abstract final class AppSpace {
  static const xxs = 2.0;
  static const line = 3.0; // jarak antar baris teks (nama ↔ meta)
  static const xs = 4.0;
  static const sm = 6.0;
  static const md = 8.0;
  static const lg = 10.0;
  static const xl = 12.0;
  static const xxl = 14.0;
  static const section = 16.0; // jarak antar seksi
  static const card = 16.0; // padding kartu
  static const big = 20.0;
  static const huge = 24.0;

  static const screen = EdgeInsets.fromLTRB(24, 20, 24, 24);
  static const screenH = 24.0;
  static const chip = EdgeInsets.symmetric(horizontal: 10, vertical: 4);
  static const chipLarge = EdgeInsets.symmetric(horizontal: 12, vertical: 6);
  static const chipTiny = EdgeInsets.symmetric(horizontal: 8, vertical: 3); // badge jenis dompet
  static const chipFilter = EdgeInsets.symmetric(horizontal: 14); // chip filter Riwayat
  static const badgeMini = EdgeInsets.symmetric(horizontal: 6, vertical: 1); // badge AUTO
  static const bubble = EdgeInsets.symmetric(horizontal: 14, vertical: 10);
  static const field = EdgeInsets.symmetric(horizontal: 16);

  // Statistik (docs/design/04-statistik.html)
  static const statsSummary = EdgeInsets.symmetric(horizontal: 18, vertical: 16); // kartu total keluar
  static const statsYearChip = EdgeInsets.symmetric(horizontal: 14, vertical: 8); // chip tahun di header
  static const statsTip = EdgeInsets.symmetric(horizontal: 6, vertical: 2); // label nilai batang
  static const statsBubbleLift = 18.0; // balon Dompi naik dari dasar baris

  // Akun (docs/design/12-akun.html)
  static const profileCard = EdgeInsets.all(18); // kartu profil kuning
  static const profileDompiInset = 64.0; // ruang kanan kartu profil agar teks tak tertutup Dompi

  // Intro (docs/design/01-intro.html)
  static const introScreen = EdgeInsets.all(24); // padding layar Intro
  static const introBubbleTop = 8.0; // balon "Halo! Aku Dompi" dari atas area Dompi
  static const introDompiTop = 40.0; // Dompi turun di bawah balon
  static const nicknameBubbleLift = 30.0; // balon "Yuk kenalan!" naik dari dasar Dompi

  // Scan struk (docs/design/13-review-struk.html, 14-detail-struk.html)
  static const receiptCard = EdgeInsets.all(12); // kartu kuning info struk
  static const receiptItem = EdgeInsets.symmetric(horizontal: 12, vertical: 10); // kartu item & banner
  static const receiptThumb = EdgeInsets.all(6); // isi gambar mini struk
  static const receiptChip = EdgeInsets.symmetric(horizontal: 10); // chip kategori / orang
  static const receiptBottom = EdgeInsets.fromLTRB(24, 12, 24, 20); // bar bawah Simpan
  static const receiptPaper = EdgeInsets.fromLTRB(16, 16, 16, 22); // isi kertas struk (di atas gerigi)
  static const receiptRecorded = EdgeInsets.symmetric(horizontal: 14, vertical: 2); // kartu "Dicatat sebagai"
  static const receiptPaperRow = EdgeInsets.symmetric(vertical: 3); // baris item di kertas struk
}

/// Ukuran komponen.
abstract final class AppSize {
  static const minTouch = 44.0; // target sentuh minimum
  static const buttonPrimary = 60.0;
  static const buttonMedium = 56.0;
  static const buttonSecondary = 44.0;
  static const iconButton = 44.0;
  static const keyAmount = 48.0; // keypad di Catat
  static const keyPin = 58.0; // keypad di PIN
  static const pinCompactHeight = 700.0; // tinggi layar PIN di bawah ini → tanpa Dompi
  static const tabs = 44.0;
  static const field = 56.0;
  static const fieldSearch = 50.0; // kolom cari Riwayat
  static const quickAction = 64.0; // tombol cepat Beranda
  static const toggleWidth = 56.0;
  static const toggleHeight = 32.0;
  static const toggleKnob = 23.0;
  static const toggleInset = 2.0;
  static const progress = 18.0;
  static const progressSmall = 14.0;
  static const progressLarge = 22.0;
  static const stripeWidth = 8.0;
  static const navHeight = 84.0;
  static const navSlot = 60.0;
  static const navIcon = 24.0;
  static const navCenter = 60.0;
  static const navCenterIcon = 28.0;
  static const navCenterOverhang = 6.0; // tombol + menonjol di atas bar
  static const icon = 20.0;
  static const iconLarge = 24.0;
  static const iconChip = 14.0; // ikon di chip filter
  static const badgeOffset = -6.0; // badge di pojok kanan atas tombol ikon

  // Chip filter.
  static const chipFilter = 36.0;

  // CategoryTile (Catat).
  static const categoryTileWidth = 76.0;
  static const categoryTileHeight = 72.0;
  static const categoryIcon = 22.0;

  // TxRow.
  static const txIcon = 40.0;
  static const txAmountMaxFraction = 0.45; // nominal maks 45% lebar baris, sisanya dikecilkan

  // WalletCard.
  static const walletAction = 40.0; // tinggi tombol Top up/Transfer/Riwayat
  static const walletDeco = 90.0; // lingkaran dekor
  static const walletDecoOffset = -26.0; // lingkaran menjorok keluar kanan-atas

  // Garis putus-putus.
  static const dash = 6.0;
  static const dashGap = 4.0;

  // Maskot Dompi (lebar = tinggi, viewBox SVG 200×200).
  static const dompiHero = 190.0; // Intro
  static const dompiCelebrate = 170.0; // Tersimpan
  static const dompiPinDone = 150.0; // PIN selesai (celebrate)
  static const dompiPin = 120.0; // PIN
  static const dompiCard = 104.0; // kartu saldo Beranda, Masuk
  static const dompiAlert = 96.0; // Budget (panic)
  static const dompiSmall = 76.0; // Statistik, Akun

  // Baris menu (Akun).
  static const menuRow = 56.0; // tinggi minimum baris
  static const menuIcon = 38.0; // kotak ikon berwarna
  static const menuGlyph = 18.0; // ikon di dalam kotak & chevron

  // Beranda.
  static const eyeIcon = 18.0; // ikon mata di kartu saldo
  static const quickActionIcon = 26.0; // ikon tombol cepat
  static const progressAlert = 20.0; // progress kartu peringatan budget
  static const dompiMini = 56.0; // Dompi kecil di kartu peringatan budget
  static const dompiPeekRight = -10.0; // Dompi mengintip keluar kartu saldo (kanan)
  static const dompiPeekBottom = -14.0; // Dompi mengintip keluar kartu saldo (bawah)
  static const dompiCardInset = 72.0; // ruang kanan di kartu saldo agar teks tak tertutup Dompi

  // Kotak PIN (layar PIN).
  static const pinBoxWidth = 44.0;
  static const pinBoxHeight = 52.0;
  static const pinDot = 14.0; // titik hitam di kotak terisi

  // Catat transaksi (docs/design/03-catat.html).
  static const scanButton = 52.0; // tombol scan struk di kartu nominal
  static const fieldCompact = 44.0; // kolom catatan & tombol tanggal
  static const amountCard = 72.0; // tinggi kartu nominal (ringkas, muat satu layar)
  static const keyAmountMin = 40.0; // tinggi tombol keypad Catat minimal (mengisi sisa tinggi)
  static const keyAmountMax = 56.0; // ... dan maksimal
  static const categoryTileCompactHeight = 56.0; // tile kategori ringkas di Catat
  static const categoryTileMinWidth = 56.0; // lebar tile dihitung dari lebar layar, dibatasi ini
  static const categoryTileMaxWidth = 84.0;
  static const categoryVisibleTiles = 4.0; // tile penuh yang terlihat ...
  static const categoryPeekFraction = 1 / 3; // ... + sebagian tile berikutnya mengintip
  static const scrollFade = 24.0; // lebar gradasi pudar tanda list masih berlanjut
  // Tinggi minimal layout Catat normal (header & tab terpisah, keypad 4×44);
  // di bawah ini tab naik ke baris header.
  static const addCompactHeight = 634.0;
  static const addTextScaleMax = 1.15; // batas skala teks di Catat supaya muat satu layar
  static const walletPillRow = 48.0; // baris pill dompet (area sentuh 44 + bayangan)
  static const pillRowLabel = 40.0; // label "Dari"/"Ke" di depan pill dompet
  static const categoryRowPadTop = 2.0; // ruang tile terpilih yang naik (−2)
  static const categoryRowPadBottom = 8.0; // ruang bayangan tile terpilih (5)

  // Dompet (docs/design/08-dompet.html) & pemilih warna.
  static const dashedButton = 56.0; // tombol garis putus "Tambah dompet"
  static const dashLong = 8.0; // garis putus tombol tambah
  static const dashLongGap = 6.0;
  static const colorSwatch = 44.0; // bulatan pilihan warna
  static const swatchMark = 12.0; // titik hitam di warna terpilih
  static const chipMaxWidth = 170.0; // chip total di header Dompet

  // Tersimpan (docs/design/07-tersimpan.html).
  static const buttonPair = 58.0; // dua tombol berdampingan "Catat lagi" / "Ke beranda"
  static const savedIcon = 44.0; // kotak ikon kategori di kartu ringkasan
  static const progressMedium = 16.0; // progress budget di kartu Tersimpan
  static const streakBox = 24.0; // tinggi kotak streak
  static const streakDays = 7; // jumlah kotak streak
  static const dompiSavedMin = 56.0; // Dompi disembunyikan kalau ruang tersisa lebih kecil dari ini
  static const savedTextScaleMax = 1.3; // batas skala teks supaya tombol tetap terlihat tanpa scroll
  static const confettiWidths = [10.0, 12.0, 14.0]; // pilihan lebar potongan konfeti
  static const confettiHeights = [10.0, 16.0, 20.0]; // pilihan tinggi potongan konfeti

  // Budget & Target (docs/design/09-budget-target.html)
  static const goalNameMaxLength = 40; // panjang nama target maksimal
  static const goalDeadlineYears = 30; // tenggat paling jauh (tahun dari sekarang)
  static const goalDefaultDeadlineDays = 90; // tanggal awal pemilih tenggat target baru

  // Statistik (docs/design/04-statistik.html)
  static const statsChart = 160.0; // tinggi area batang (label nilai + batang + nama bulan)
  static const statsBarGap = 10.0; // jarak antar batang (jadi area sentuh, slot tetap >= 44)
  static const statsBarMin = 6.0; // batang bernilai 0 tetap kelihatan
  static const statsTipReserve = 28.0; // ruang label nilai di atas batang tertinggi (dikali skala teks)
  static const statsProgress = 16.0; // progress "Paling banyak buat"
  static const statsTopCategories = 5; // maks kategori teratas
  static const statsMonthRow = 48.0; // baris chip bulan (area sentuh 44 + bayangan)
  static const statsTrend = 9.0; // segitiga naik/turun di chip perbandingan

  // Intro (docs/design/01-intro.html)
  static const introDeco = 360.0; // lingkaran dekor mint
  static const introDecoRight = -120.0; // ... menjorok keluar kanan layar
  static const introDecoTop = 380.0; // ... dari atas layar
  static const introDompiMin = 64.0; // Dompi disembunyikan kalau ruang lebih kecil dari ini
  static const introTextScaleMax = 1.3; // batas skala teks supaya tombol tetap terlihat tanpa scroll
  static const nicknameMaxLength = 20; // panjang nama panggilan maksimal

  // Utang & piutang (docs/design/11-utang.html)
  static const debtAvatar = 48.0; // avatar bulat inisial di kartu orang
  static const debtPersonMaxLength = 40; // panjang nama orang maksimal
  static const debtNoteMaxLength = 60; // panjang catatan maksimal

  // M3: paylater, catat otomatis, badge notifikasi
  static const countBadge = 20.0; // badge angka merah di tombol lonceng
  static const countBadgeMax = 9; // lebih dari ini tampil "9+"
  static const dueDayMax = 28; // tanggal jatuh tempo paylater 1–28
  static const dueDayCell = 44.0; // kotak pilihan tanggal jatuh tempo
  static const dueSoonDays = 3; // jatuh tempo ≤ 3 hari ikut badge lonceng

  // Akun (docs/design/12-akun.html)
  static const profileAvatar = 60.0; // kotak inisial kartu profil
  static const profilePeekRight = -6.0; // Dompi mengintip keluar kartu profil (kanan)
  static const profilePeekTop = -30.0; // Dompi mengintip keluar kartu profil (atas)
  static const radioDot = 22.0; // bulatan pilihan mode periode budget

  // Scan struk pintar (docs/design/13-review-struk.html, 14-detail-struk.html)
  static const buttonCompact = 52.0; // tombol "Ubah" / "Hapus struk"
  static const receiptThumbWidth = 52.0; // gambar mini struk
  static const receiptThumbHeight = 64.0;
  static const receiptThumbHead = 4.0; // tebal garis tebal (judul/total) gambar mini
  static const receiptThumbLine = 3.0; // tebal garis isi gambar mini
  static const receiptEditButton = 40.0; // tombol pensil di kartu kuning (area sentuh tetap 44)
  static const receiptCheck = 26.0; // kotak centang item (area sentuh tetap 44)
  static const receiptCheckIcon = 16.0;
  static const receiptChip = 28.0; // chip kategori / orang di kartu item (area sentuh tetap 44)
  static const receiptBannerButton = 36.0; // tombol banner selisih (area sentuh tetap 44)
  static const receiptBannerIcon = 18.0;
  static const receiptPhotoIcon = 16.0; // ikon tombol "Foto" Detail struk
  static const receiptTeeth = 10.0; // tinggi gerigi bawah kertas struk
  static const receiptToothWidth = 10.0; // lebar satu gerigi
  static const receiptTiltDeg = -0.6; // kertas struk sedikit miring
  static const receiptAmountMaxFraction = 0.42; // kolom harga maks 42% lebar kartu item
  static const merchantMaxLength = 60; // panjang nama toko maksimal
  static const receiptItemNameMaxLength = 60; // panjang nama item maksimal
  static const paymentMethodMaxLength = 20; // panjang metode bayar maksimal
  // Tinggi layar minimal agar kartu info & banner Review tetap di atas (desain);
  // di bawah ini ikut digulir bersama daftar item.
  static const receiptFixedTopMinHeight = 780.0;
}

/// Durasi animasi.
abstract final class AppDuration {
  static const press = Duration(milliseconds: 80);
  static const select = Duration(milliseconds: 150);
  static const progress = Duration(milliseconds: 400);
  static const pop = Duration(milliseconds: 500);
  static const bob = Duration(seconds: 3); // satu siklus naik-turun Dompi
  static const bobPanic = Duration(milliseconds: 1200); // bob cepat saat panik
  static const toast = Duration(seconds: 1); // snackbar singkat (galeri)
  static const countUp = Duration(milliseconds: 1400); // angka saldo naik 0 → nilai
  static const pinPop = Duration(milliseconds: 250); // titik PIN muncul
  static const shake = Duration(milliseconds: 400); // kotak PIN goyang saat salah
  static const snack = Duration(seconds: 2); // snackbar info singkat (mis. "Tersimpan!")
  static const undo = Duration(seconds: 5); // snackbar "Urungkan" setelah hapus (PRD §5)
  static const debounce = Duration(milliseconds: 300); // jeda ketik sebelum cari (Riwayat)
  static const savedAutoBack = Duration(seconds: 4); // Tersimpan → Beranda kalau tidak disentuh (PRD §6.5)
  static const savedTick = Duration(seconds: 1); // langkah hitung mundur Tersimpan
  static const confettiMin = Duration(milliseconds: 2600); // satu kali jatuh, tercepat
  static const confettiMax = Duration(milliseconds: 4200); // ... terlambat
  static const confettiDelayMax = Duration(milliseconds: 2500); // jeda acak sebelum mulai jatuh
}

/// Parameter gerak (animasi) di luar durasi.
abstract final class AppMotion {
  static const bobLift = 10.0; // px, Dompi naik saat bob
  static const bobTiltDeg = 2.0; // derajat, miring −2° ↔ 2°
  static const popFrom = 0.6; // skala awal pop
  static const popOvershoot = 1.08; // skala puncak pop sebelum mantul ke 1
  static const popRiseWeight = 60.0; // porsi (%) fase naik ke overshoot
  static const popSettleWeight = 40.0; // porsi (%) fase mantul ke 1
  static const popFadeEnd = 0.4; // opacity penuh di 40% durasi pop
  static const disabledOpacity = 0.5; // elemen nonaktif tampil pudar
  static const offOpacity = 0.6; // item struk yang tidak dicentang
  static const shakeOffset = 10.0; // px, simpangan goyang kotak PIN
  static const shakeCycles = 3.0; // jumlah ayunan kiri-kanan
  static const confettiCount = 18; // potongan konfeti (Tersimpan)
  static const confettiFall = 900.0; // px, jarak jatuh minimal
  static const confettiStart = 40.0; // px, mulai di atas layar
  static const confettiSpinDeg = 540.0; // derajat putaran selama jatuh
  static const confettiCycles = 2; // tiap potongan jatuh sekian kali lalu konfeti berhenti (hemat baterai)
}

/// Tipografi Lexend.
abstract final class AppText {
  static const family = 'Lexend';

  static const display = TextStyle(
      fontFamily: family, fontSize: 46, fontWeight: FontWeight.w900, letterSpacing: -2, color: AppColors.ink);
  static const amountXL = TextStyle(
      fontFamily: family, fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: -1.5, color: AppColors.ink);
  static const amountL = TextStyle(
      fontFamily: family, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1.5, color: AppColors.ink);
  static const title = TextStyle(
      fontFamily: family, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: AppColors.ink);
  static const titleLarge = TextStyle(
      fontFamily: family, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: AppColors.ink);
  static const section = TextStyle(
      fontFamily: family, fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const button = TextStyle(
      fontFamily: family, fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const buttonSmall = TextStyle(
      fontFamily: family, fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink);
  static const key = TextStyle(
      fontFamily: family, fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const keyLarge = TextStyle(
      fontFamily: family, fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const tab = TextStyle(
      fontFamily: family, fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const body = TextStyle(
      fontFamily: family, fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink);
  static const bodyMed = TextStyle(
      fontFamily: family, fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink);
  static const input = TextStyle(
      fontFamily: family, fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink);
  static const bubble = TextStyle(
      fontFamily: family, fontSize: 14, fontWeight: FontWeight.w800, height: 1.4, color: AppColors.ink);
  static const label = TextStyle(
      fontFamily: family, fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink);
  static const amountM = TextStyle(
      fontFamily: family, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -1, color: AppColors.ink);
  static const cardTitle = TextStyle(
      fontFamily: family, fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const amountRow = TextStyle(
      fontFamily: family, fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const amountRowIn = TextStyle(
      fontFamily: family, fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.green);
  static const labelHeavy = TextStyle(
      fontFamily: family, fontSize: 13, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const tileLabel = TextStyle(
      fontFamily: family, fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.ink);
  static const meta = TextStyle(
      fontFamily: family, fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.ink);
  static const caption = TextStyle(
      fontFamily: family, fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted);
  static const chip = TextStyle(
      fontFamily: family, fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.ink);
  static const groupTitle = TextStyle(
      fontFamily: family, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.5, color: AppColors.ink);
  static const badge = TextStyle(
      fontFamily: family, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.5, color: AppColors.ink);
  static const badgeMini = TextStyle(
      fontFamily: family, fontSize: 10, fontWeight: FontWeight.w900, color: AppColors.ink);
  // Lexend 700 tidak dibundel (cuma 500/600/800/900) → pakai 800.
  static const nav = TextStyle(
      fontFamily: family, fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.ink);
  static const navActive = TextStyle(
      fontFamily: family, fontSize: 11, fontWeight: FontWeight.w900, color: AppColors.green);
  static const tooltip = TextStyle(
      fontFamily: family, fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.surface);
  static const labelLarge = TextStyle(
      fontFamily: family, fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink); // "Total saldo"
  static const titleSmall = TextStyle(
      fontFamily: family, fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.ink); // judul kartu kecil
  static const hint = TextStyle(
      fontFamily: family, fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink); // kalimat saran
  static const link = TextStyle(
      fontFamily: family, fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.green); // "Lihat semua"

  // Budget & Target (docs/design/09-budget-target.html)
  static const goalPercent = TextStyle(
      fontFamily: family, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: AppColors.ink);

  // Statistik (docs/design/04-statistik.html)
  static const statsAmount = TextStyle(
      fontFamily: family, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -1, color: AppColors.ink);
  static const statsHint = TextStyle(
      fontFamily: family, fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted); // "Tap batang ..."

  // Intro (docs/design/01-intro.html)
  static const introLogo = TextStyle(
      fontFamily: family, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -1, color: AppColors.green);
  static const introLogoSmall = TextStyle(
      fontFamily: family, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -1, color: AppColors.green);
  static const introTitle = TextStyle(
      fontFamily: family, fontSize: 48, fontWeight: FontWeight.w900, letterSpacing: -2, height: 0.95,
      color: AppColors.ink);
  static const introLead = TextStyle(
      fontFamily: family, fontSize: 16, fontWeight: FontWeight.w600, height: 1.45, color: AppColors.ink);
  static const introBubble = TextStyle(
      fontFamily: family, fontSize: 15, fontWeight: FontWeight.w800, height: 1.3, color: AppColors.ink);
  static const introBubbleTitle = TextStyle(
      fontFamily: family, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: AppColors.ink);

  // Scan struk pintar (docs/design/13-review-struk.html, 14-detail-struk.html)
  static const itemName = TextStyle(
      fontFamily: family, fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.ink); // nama item
  static const itemAmount = TextStyle(
      fontFamily: family, fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.ink); // harga item
  static const itemChip = TextStyle(
      fontFamily: family, fontSize: 11, fontWeight: FontWeight.w900, color: AppColors.ink); // chip kategori/orang

  /// Font monospace sistem (offline, tanpa aset) untuk kertas struk.
  static const monoFamily = 'monospace';
  static const receiptMono = TextStyle(
      fontFamily: monoFamily, fontSize: 12, fontWeight: FontWeight.w400, height: 1.4, color: AppColors.ink);
  static const receiptMonoMuted = TextStyle(
      fontFamily: monoFamily, fontSize: 12, fontWeight: FontWeight.w400, height: 1.4, color: AppColors.paperMuted);
  static const receiptMonoAmount = TextStyle(
      fontFamily: monoFamily, fontSize: 12, fontWeight: FontWeight.w600, height: 1.4, color: AppColors.ink);
  static const receiptMonoTotal = TextStyle(
      fontFamily: monoFamily, fontSize: 14, fontWeight: FontWeight.w700, height: 1.4, color: AppColors.ink);
}

/// Palet warna pilihan user (dompet, kategori). Urutan = urutan tampil.
abstract final class AppPalette {
  static const pastel = <Color>[
    AppColors.mint,
    AppColors.sky,
    AppColors.lilac,
    AppColors.peach,
    AppColors.pink,
    AppColors.butter,
  ];

  // Budget & Target (docs/design/09-budget-target.html)
  /// Warna kartu target bergiliran (desain: mint lalu lilac).
  static const goalCards = <Color>[
    AppColors.mint,
    AppColors.lilac,
    AppColors.sky,
    AppColors.peach,
    AppColors.butter,
    AppColors.pink,
  ];

  // Statistik (docs/design/04-statistik.html)
  /// Warna batang 6 bulan (lama → baru); batang terpilih pakai [AppColors.green].
  static const statsBars = <Color>[
    AppColors.sky,
    AppColors.lilac,
    AppColors.pink,
    AppColors.butter,
    AppColors.peach,
    AppColors.mint,
  ];

  /// Warna isi progress kategori teratas per peringkat.
  static const statsRank = <Color>[
    AppColors.orange,
    AppColors.chartPurple,
    AppColors.chartBlue,
    AppColors.greenLight,
    AppColors.red,
  ];
}
