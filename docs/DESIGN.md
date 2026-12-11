# DESIGN.md — Dompetku (gaya kartun tebal)

Panduan visual untuk mengubah desain menjadi widget Flutter. Kalau ada yang bertentangan, **DESIGN.md menang untuk tampilan** dan **PRD.md menang untuk perilaku/fitur**.

## 0. File referensi
- `docs/design/01-intro.html` … `12-akun.html` — sumber desain asli tiap layar (ukuran frame 390×844, satuan px = logical pixel Flutter).
  File ini format kanvas desain: **tidak bisa dibuka langsung di browser** (butuh runtime kanvas). Baca sebagai referensi: semua warna, ukuran, jarak, border, radius, dan teks ada di atribut `style="…"` dan isi elemennya. Bagian `<script>` di bawah berisi data contoh dan logika interaksi.
- `assets/dompi/dompi_{happy,wave,celebrate,panic}.svg` — maskot Dompi siap pakai (`flutter_svg`), viewBox 200×200.

| File | Layar |
|---|---|
| 01-intro | Intro / onboarding |
| 02-beranda | Beranda |
| 03-catat | Catat transaksi |
| 04-statistik | Statistik |
| 05-masuk | *(dihapus dari scope — dipakai jadi referensi gaya form/tab saja)* |
| 06-pin | Buat PIN / buka kunci |
| 07-tersimpan | Tersimpan (sukses) |
| 08-dompet | Dompet |
| 09-budget-target | Budget & Target |
| 10-riwayat | Riwayat |
| 11-utang | Utang & piutang |
| 12-akun | Akun & pengaturan |

## 1. Token

### Warna
```dart
ink        #111111   // teks, garis, bayangan
bg         #F3F7EA   // latar semua layar
surface    #FFFFFF
green      #12892C   // tombol utama (teks putih), aksen, angka pemasukan
greenLight #2DC653   // progress aman, badan Dompi
greenDark  #1E9E42   // tutup dompet Dompi
yellow     #FFE14D   // kartu saldo, item terpilih, layar Tersimpan
mint       #C9F2D0
peach      #FFDCC7
sky        #CFE6FF
lilac      #E4DBFF
pink       #FFD1E1
butter     #FFF1A8
red        #FF6B6B   // budget jebol, badge notifikasi
redText    #B42318   // teks "Keluar" / bahaya
orange     #FF9F43   // budget ≥ 80%
muted      #3F4A3B   // teks sekunder (kontras ≥ 4.5:1 di bg)
divider    #D3D8C8   // garis putus-putus antar baris
track      #E5E7DD   // sakelar mati
```
Warna kategori default: Makan peach · Transport sky · Kos lilac · Kuota mint · Nongkrong pink · Belanja butter.
Warna dompet default: BCA sky · GoPay mint · Dana lilac · Cash peach.

### Tipografi — Lexend
| Nama | Size | Weight | Letter-spacing | Contoh |
|---|---|---|---|---|
| display | 46–48 | 900 | −2 | "Duit aman, hidup tenang." / "Tersimpan!" |
| amountXL | 38–40 | 900 | −1.5 | nominal di Catat, saldo dompet terpilih |
| amountL | 32–34 | 900 | −1.5 | total saldo beranda, ringkasan statistik |
| title | 22–24 | 900 | −0.5 | judul layar |
| section | 16–18 | 900 | 0 | "Transaksi terakhir" |
| body | 15 | 800 | 0 | nama transaksi, label tombol sekunder |
| bodyMed | 14–16 | 600 | 0 | paragraf, isi balon chat |
| caption | 12–13 | 600–700 | 0 | meta "GoPay · 12.10" |
| badge | 11–12 | 900 | 0.5–1 | "JEBOL", "AUTO", "ATUR DUIT TANPA PUSING" |

### Bentuk
| Token | Nilai |
|---|---|
| border tebal | 3 px (kartu besar, tombol utama) |
| border sedang | 2.5 px (input, tile, chip besar, kotak PIN) |
| border tipis | 2 px (avatar kecil, chip kecil, kotak streak) |
| shadow S / M / L / XL | offset (2,2) / (3,3) / (4,4)–(5,5) / (6,6), **blur 0**, warna ink |
| radius | tile 12–14 · tombol 14–16 · kartu 20–22 · kartu hero 24 · pill 999 |
| padding layar | horizontal 24, atas 20, bawah 24 |
| jarak antar seksi | 14–16 |

Aturan bayangan: kartu hero/utama XL, kartu konten L, tombol & tile M, elemen kecil S. Elemen **terpilih** naik satu tingkat (shadow lebih besar + `translate(-2,-2)`).

## 2. Interaksi & animasi
| Pola | Spesifikasi |
|---|---|
| Tombol kepencet | onTapDown: translate (offset, offset) + shadow 0 dalam 80 ms; onTapUp: balik |
| Item terpilih | warna → yellow, shadow M→L, translate(−2,−2), 150 ms |
| Dompi bob | translateY 0 → −10 → 0 + rotate −2°→2°, 3 s, ease-in-out, ulang (mode panic: 1.2 s) |
| Pop masuk | scale 0.6 → 1.08 → 1, opacity 0→1, 500 ms |
| Konfeti (Tersimpan) | 18 potongan kotak/bulat bergaris 2 px, warna acak, jatuh 900 px + rotate 540°, 2.6–4.2 s, delay acak 0–2.5 s, ulang |
| Grafik batang | tiap batang pop/scale dari bawah, stagger 60 ms |
| Count-up saldo | 0 → nilai, 1.4 s, easeOutCubic |
| Progress bar | lebar animasi 400 ms saat data berubah |

## 3. Komponen (spesifikasi untuk `lib/core/widgets/`)

**BrutalBox** — Container: color, border ink (2/2.5/3), radius, shadow S–XL.

**BrutalButton** — tinggi 56–60 (utama) / 44–48 (sekunder) / 52 (keypad 48–58); variant: `primary` (green, teks putih 18/900), `yellow`, `white`, `peach` (hapus), `danger` (white + teks redText). Efek kepencet wajib.

**BrutalChip / Badge** — pill, border 2, padding 4×10, teks 11–12/900. Varian warna sesuai status.

**BrutalTabs** — kontainer putih border 2.5 radius 16 tinggi 44, sel dipisah garis 2.5; sel aktif yellow (atau warna tipe: Keluar peach, Masuk mint, Transfer sky).

**BrutalToggle** — 56×32, radius 16, border 2.5; track green(#2DC653)/track; knob 23 px putih border 2.5.

**BrutalProgress** — tinggi 14–22, radius setengah tinggi, border 2.5, isi berakhir dengan garis kanan 2.5; warna: aman greenLight, hati-hati orange, jebol red. Opsi motif strip diagonal 45° (orange `#FF9F43/#FFB86B` atau green `#12892C/#2DC653`, lebar 8–10).

**BrutalTextField** — tinggi 56, radius 16, border 2.5, shadow M, label di atas 13/800.

**Keypad** — grid 3 kolom gap 8–10; tombol putih border 2.5 shadow M radius 14–16; `⌫` peach; teks 20–22/900. Urutan: 1–9, `000`, 0, `⌫` (PIN: kosong, 0, `⌫`, dan slot kosong diganti tombol sidik jari saat buka kunci).

**CategoryTile** — 76×72, radius 18, border 2.5, ikon 22 + label 12/800; warna kategori; terpilih yellow + shadow XL-ish (5,5) + translate(−2,−2), lainnya shadow (2,2).

**WalletCard** — radius 22, border 3, padding 16, lingkaran dekor 90 px (border 3, putih 50%) di pojok kanan atas; nama 16/900 + badge jenis; saldo 28/900; saat terpilih muncul 3 tombol 40 px (Top up putih, Transfer putih, Riwayat hitam-teks kuning).

**TxRow** — tinggi ±60; ikon 40×40 radius 12 border 2 warna kategori berisi inisial 2 huruf 12/900; nama 15/800; meta 12/600 + badge `AUTO` (yellow, border 1.5, 10/900); nominal 15/900 (masuk green, keluar ink, prefiks `−`/`+`). Pemisah antar baris: garis putus-putus 2 px divider.

**SpeechBubble** — radius 18 18 18 4 (ekor kiri bawah), border 2.5, shadow M, teks 13–15/800.

**BrutalBottomNav** — tinggi 84, putih, border atas 3; 5 slot lebar 60: ikon 24 stroke 2.4 + label 11; aktif: warna green, weight 900, ikon diisi mint. Slot tengah: tombol 60×60 radius 20 green border 3 shadow (4,4), naik −34 px, ikon + putih 28.

**DompiMascot(mood, size)** — pakai SVG di `assets/dompi/`, bungkus animasi bob.

## 4. Layout tiap layar (ringkas)
Semua ukuran px pada frame 390×844. Detail persis: buka file `docs/design/` yang sesuai.

**01 Intro** — bg + lingkaran dekor mint `#CDEFC4` 360 px di kanan bawah. Header: logo "dompetku" 26/900 green + tombol "Masuk" putih (ubah jadi "Lewati"). Badge pill "ATUR DUIT TANPA PUSING". Judul display 2 baris, baris kedua green. Paragraf 16/600. Area tengah: SpeechBubble "Halo! Aku Dompi, penjaga duitmu." di kiri atas + Dompi 190 bob. Bawah: tombol primary "Mulai gratis" + tombol yellow "Lihat cara kerjanya" (ikon petir).

**02 Beranda** — header: logo 22/900 green, tombol lonceng 44 (badge merah angka), avatar 44 peach inisial. Kartu saldo yellow radius 24 shadow XL: label + ikon mata, saldo amountL, chip "▲ 5,5jt masuk" mint & "▼ 3,1jt keluar" putih, Dompi 104 di pojok kanan bawah keluar kartu (−10, −14). Grid 4 tombol cepat 64×64 radius 18 (Catat mint, Scan struk sky, Transfer lilac, Target peach) + label 12/800. Kartu budget putih: judul + chip "82% · hati-hati" peach, progress strip orange, kalimat saran. "Transaksi terakhir" + "Lihat semua" green → kartu putih berisi 3 TxRow. BottomNav (Beranda aktif).

**03 Catat** — header tombol kembali 44 + judul. BrutalTabs Keluar/Masuk/Transfer. Kartu nominal putih shadow (5,5): label "Nominal" + amountXL (hijau jika Masuk) + tombol scan 52×52 sky + tombol "Tempel dari notifikasi" 52×52 butter (ikon tempel, PRD §7.2; hanya saat catat baru). Baris CategoryTile scroll horizontal. Baris pill dompet (terpilih: hitam, teks kuning). Keypad (tinggi tombol 48). Tombol primary "Simpan" 60.

**04 Statistik** — judul + chip tahun. Kartu ringkasan mint: "Keluar Desember" + amountL + chip delta (peach jika naik). Kartu grafik putih: hint 13/700, 6 batang (lebar flex, tinggi maks 104, radius 10 10 4 4, border 2.5, warna pastel berbeda tiap bulan, terpilih green + shadow (4,4) + badge nilai kuning di atasnya), label bulan. "Paling banyak buat": 3 baris label + nominal + progress (Makan orange, Kos `#A78BFA`, Transport `#60A5FA`). Bawah: Dompi 76 + SpeechBubble peach insight. BottomNav (Statistik aktif).

**06 PIN** — header kembali + badge "LANGKAH 2/2". Dompi 120 (selesai: celebrate 150). Judul 28/900 + sub 15/600. 6 kotak 44×52 radius 12 border 2.5 (terisi yellow + shadow M + titik hitam 14 pop; selesai: mint). Keypad tinggi 58. Selesai: kartu toggle "Buka pakai sidik jari" (tinggi 64) + tombol primary "Masuk ke dompetku".

**07 Tersimpan** — bg yellow penuh + konfeti. Dompi celebrate 170 pop. Display "Tersimpan!". Kartu putih: ikon kategori 44 + nama + meta + nominal 18/900. Kartu putih: "Budget makan masih aman" + 84% + progress greenLight; "7 hari beruntun" + 7 kotak 24 px (6 mint, hari ini green). Bawah 2 tombol berdampingan: "Catat lagi" putih, "Ke beranda" primary.

**08 Dompet** — header kembali + judul + chip total yellow. 4 WalletCard bertumpuk vertikal gap 16; satu terpilih. Tombol garis putus 3 px "Tambah dompet". BottomNav.

**09 Budget & Target** — judul + tombol + yellow 44. BrutalTabs Budget/Target. Tab Budget: Dompi panic 96 (bob cepat) + SpeechBubble peach "Waduh! Budget nongkrong udah jebol Rp 50rb."; kartu putih "Desember / sisa 23 hari" berisi baris: label + chip status (AMAN mint / 82% peach / JEBOL red), progress 18 px, "Rp terpakai dari Rp limit" 12/600. Tab Target: Dompi happy + balon mint; kartu target (mint/lilac) nama 18/900 + % 26/900, progress strip hijau 22 px, "Rp 3,2jt / 5jt · Mar 2027" + tombol kecil yellow "+ Tabung". BottomNav (Target aktif).

**10 Riwayat** — header kembali + judul + tombol "Excel" mint. Kolom cari 50 radius 16 shadow M. Chip filter Semua/Keluar/Masuk/Auto (aktif hitam teks kuning, lainnya putih shadow S). List scroll: per hari badge pill tanggal + total kanan, lalu kartu putih berisi TxRow. BottomNav.

**11 Utang** — header kembali + judul. 2 kartu ringkasan (mint "Orang utang ke kamu", peach "Kamu utang") nominal 22/900. BrutalTabs "Piutang (2)" / "Utang (1)". Kartu orang putih shadow (5,5): avatar bulat 48 pastel inisial, nama 16/900, catatan, nominal + chip jatuh tempo (peach jika dekat), progress cicilan 14 px + teks, 2 tombol: primary "Ingatkan via WA" (2fr) + putih "Lunas" (1fr). Tombol garis putus "Catat utang baru". BottomNav.

**12 Akun** — kartu profil yellow shadow XL: avatar 60 peach radius 18 border 3, nama 22/900, "7 hari beruntun · 4 dompet", Dompi 76 nongkrong di atas kanan (−6, −30). Grup berjudul badge 13/900 (OTOMATIS, KEAMANAN & TAMPILAN, DATA): kartu putih berisi baris 56 px — ikon 38 kotak warna, label 15/800 + sub 12/600, kanan BrutalToggle atau chevron. Tombol "Keluar" putih teks redText (ganti fungsi jadi "Kunci aplikasi"). BottomNav (Akun aktif).

## 5. Ikon
Gaya garis (stroke 2.4–3, round cap), bukan ikon terisi. Pakai `lucide_icons` atau path SVG dari file desain. Jangan pakai emoji.

## 6. Aksesibilitas
- Kontras: teks hitam di semua warna pastel lolos; teks putih **hanya** di green `#12892C` dengan weight ≥ 800.
- Target sentuh ≥ 44 px (tombol kecil "+ Tabung" beri padding area sentuh).
- Semua tombol ikon punya `Semantics(label: …)` / `tooltip`.
- Status budget jangan hanya warna: selalu ada teks chip (AMAN / 82% / JEBOL).
