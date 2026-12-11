# CLAUDE.md — Dompetku

Aplikasi keuangan pribadi Flutter, **100% offline**, gaya kartun tebal (neo-brutalism) dengan maskot Dompi.
Sumber kebenaran: `docs/PRD.md` (fitur & perilaku) dan `docs/DESIGN.md` (tampilan; referensi per layar di `docs/design/*.html`, maskot di `assets/dompi/`). Rencana kerja & pembagian agent: `docs/ORCHESTRATION.md`.

## Aturan keras
- **Tanpa jaringan.** Jangan tambah package yang memanggil internet (Firebase, analytics, crash reporting, google_fonts runtime, dll). Tanya dulu sebelum menambah dependency baru.
- **Uang = `int` rupiah.** Jangan pernah pakai `double` untuk nominal.
- PIN hanya disimpan sebagai hash + salt di `flutter_secure_storage`.
- Semua teks UI dalam Bahasa Indonesia santai.
- Commit git: JANGAN tambahkan baris "Co-Authored-By", "Generated with Claude Code", atau atribusi Claude/AI apa pun di pesan commit maupun PR. Pesan commit cukup format `type(scope): ringkasan`.
- Ikuti token & komponen di `lib/core/`. Jangan hardcode warna/ukuran di layar; tambahkan token kalau perlu.
- Jangan ubah skema DB tanpa menaikkan `schemaVersion` dan menulis migrasi + test migrasi.

## Stack
Flutter (Dart ≥ 3.4) · Riverpod 2 · go_router · Drift (SQLite) · flutter_secure_storage · local_auth · fl_chart · flutter_animate · Rive · Lexend (aset lokal).

## Struktur
```
lib/
  main.dart
  core/            # theme.dart (token), widgets/ (komponen Brutal*), utils/ (format rupiah, tanggal)
  data/            # database.dart (Drift), daos/, repositories/, providers.dart
  features/<fitur>/ # satu folder per layar: *_screen.dart, widgets/, *_controller.dart
test/
  unit/            # aturan bisnis & repository (pakai NativeDatabase.memory())
  widget/          # komponen inti & layar
```

## Perintah
```
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # setelah ubah tabel Drift
flutter analyze
flutter test
flutter run
flutter build apk --flavor lite --release --split-per-abi   # lite = default sideload (tanpa pembaca notifikasi)
flutter build apk --flavor full --release --target-platform android-arm64   # full = dengan catat otomatis notifikasi
```

## Definisi selesai (setiap task)
1. Sesuai PRD (kriteria terima di bagian layar terkait) dan DESIGN.md + file `docs/design/` layar terkait.
2. `flutter analyze` tanpa error/warning baru.
3. Test ditambahkan/diupdate dan `flutter test` lulus.
4. Tidak ada string uang yang diformat manual — pakai helper `rupiah()`.
5. Target sentuh ≥ 44 px, ikon-tombol punya label `Semantics`/`tooltip`.
6. Laporkan task yang selesai ke orkestrator (ID task, file yang diubah, test yang ditambah).

## Gaya kode
- Widget kecil & reusable; layar ≤ ~250 baris, pecah ke `widgets/`.
- Logika di controller/repository, bukan di `build()`.
- Nama file `snake_case`, kelas `PascalCase`, provider berakhiran `Provider`.
- Komentar seperlunya, dalam Bahasa Indonesia.
