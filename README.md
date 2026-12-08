# Dompetku — starter project

Aplikasi keuangan pribadi, **100% offline** (tanpa server, tanpa login online).
Data disimpan di database SQLite di HP, aplikasi dikunci dengan PIN + sidik jari.

## Isi starter
```
lib/
├─ main.dart                 # app, router, locale Indonesia
├─ core/theme.dart           # warna, BrutalBox, BrutalButton, format rupiah
├─ data/
│  ├─ database.dart          # skema Drift: dompet, kategori, transaksi, budget, target, utang
│  └─ providers.dart         # provider Riverpod (saldo, transaksi terbaru, kategori)
└─ features/
   ├─ lock/pin_screen.dart   # buat/verifikasi PIN + sidik jari
   ├─ home/home_screen.dart  # saldo, kartu dompet, transaksi terakhir
   └─ add/add_screen.dart    # catat transaksi (keypad, kategori, dompet)
```

## Cara menjalankan
1. Buat project Flutter kosong, lalu salin isi folder ini ke dalamnya:
   ```
   flutter create dompetku
   ```
   Timpa `pubspec.yaml` dan folder `lib/` dengan yang ada di sini.
2. Unduh font **Lexend** (gratis di Google Fonts), lalu taruh 4 file ini di `assets/fonts/`:
   `Lexend-Medium.ttf`, `Lexend-SemiBold.ttf`, `Lexend-ExtraBold.ttf`, `Lexend-Black.ttf`
3. Ambil package dan generate kode database:
   ```
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   ```
   Kalau ada versi package yang bentrok, jalankan `flutter pub upgrade --major-versions`.
4. Setting Android untuk sidik jari:
   - `android/app/src/main/kotlin/.../MainActivity.kt` →
     ```kotlin
     import io.flutter.embedding.android.FlutterFragmentActivity
     class MainActivity : FlutterFragmentActivity()
     ```
   - `android/app/src/main/AndroidManifest.xml` (di dalam `<manifest>`):
     ```xml
     <uses-permission android:name="android.permission.USE_BIOMETRIC"/>
     ```
   - `android/app/build.gradle` → `minSdk = 23`
5. Jalankan di HP: `flutter run`
6. Buat APK untuk dipasang sendiri: `flutter build apk --release`
   File ada di `build/app/outputs/flutter-apk/app-release.apk`.

## Langkah berikutnya
- Layar Statistik (`fl_chart` + `watchExpenseByCategory`)
- Layar Budget & Target, Utang, Riwayat, Akun sesuai desain kartun
- Maskot Dompi pakai Rive (ekspresi senang / panik / rayakan)
- Catat otomatis dari notifikasi (Android, `notification_listener_service`)
- Backup: export file database `dompetku.sqlite` ke Drive secara manual
