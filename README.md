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

## Setting platform

Catatan semua perubahan izin / manifest / Info.plist. Aturan: **tidak ada izin
`INTERNET` di `android/app/src/main/AndroidManifest.xml`** (izin itu hanya ada
di manifest `debug`/`profile` bawaan Flutter untuk hot reload, tidak ikut ke APK rilis).

### Android
| File | Perubahan | Alasan | Task |
|---|---|---|---|
| `app/src/main/kotlin/.../MainActivity.kt` | `MainActivity : FlutterFragmentActivity()` | `local_auth` (BiometricPrompt) butuh FragmentActivity | T-11 |
| `app/src/main/AndroidManifest.xml` | `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>` | Sidik jari / wajah | T-11 |
| `app/src/main/AndroidManifest.xml` | `android:allowBackup="false"` di `<application>` | Data `flutter_secure_storage` (hash PIN) terenkripsi kunci Keystore yang tidak ikut ter-backup; restore auto-backup bikin data rusak. Backup data pakai fitur Backup app (T-15). | T-11 |
| `app/src/main/res/values/styles.xml` | `LaunchTheme` & `NormalTheme` → `Theme.AppCompat.Light.NoActionBar` | Dialog biometrik crash di Android ≤ 8 tanpa tema AppCompat (README `local_auth`). AppCompat ikut sebagai dependensi runtime `androidx.biometric`. | T-11 |
| `app/src/main/res/values-night/styles.xml` | `LaunchTheme` & `NormalTheme` → `Theme.AppCompat.NoActionBar` | Sama, untuk mode gelap | T-11 |
| `app/build.gradle.kts` | `minSdk = 23` | PRD §3 (Android 6.0); `local_auth` tidak mendukung biometrik di bawah 23 | T-11 |
| `app/build.gradle.kts` | `ndkVersion = "27.0.12077973"` (sebelumnya `flutter.ndkVersion` = 26.3.11579264) | Plugin `file_picker`, `flutter_secure_storage`, `local_auth_android`, `path_provider_android`, `share_plus`, `sqlite3_flutter_libs`, `flutter_plugin_android_lifecycle` meminta NDK 27; NDK lebih baru kompatibel mundur. Bukan perubahan izin. | Q-7 |

Secure storage Android memakai `encryptedSharedPreferences: true`; data starter lama
dimigrasi otomatis oleh plugin.

### iOS
| File | Perubahan | Alasan | Task |
|---|---|---|---|
| `Runner/Info.plist` | `NSFaceIDUsageDescription` = "Dompetku pakai Face ID buat buka aplikasi tanpa ngetik PIN." | Wajib untuk Face ID (tanpa ini app crash saat minta Face ID) | T-11 |

### Backup & pulihkan (T-15)
Dependency: `share_plus`, `file_picker`, `cryptography` (disetujui user). File backup
(`.dompetku`) dibuat di folder cache app; DB aktif ada di
`<ApplicationDocuments>/dompetku.sqlite` (lokasi bawaan `drift_flutter`).
Implementasi: `lib/services/backup_gateways.dart` (`SharePlusGateway`,
`FilePickerGatewayImpl`) dan `lib/services/backup_cipher.dart`
(`AesGcmBackupCipher`: AES-256-GCM Dart murni dari `cryptography`, kunci PBKDF2-SHA256
300.000 iterasi; **tanpa** `cryptography_flutter`).

**Tidak ada perubahan manual** di `AndroidManifest.xml` / `Info.plist` app. Yang
ikut otomatis lewat manifest merge plugin (Android):

| Plugin | Masuk manifest hasil merge | Catatan |
|---|---|---|
| `share_plus` | `<provider ShareFileProvider>` (authority `${applicationId}.flutter.share_provider`, `exported=false`) + `<receiver SharePlusPendingIntent>` (`exported=false`) | Untuk memberi akses baca file ke aplikasi tujuan & tahu apakah share sheet ditutup. Tanpa izin baru. |
| `file_picker` | `<queries>` intent `GET_CONTENT` `*/*` | Visibilitas paket (Android 11+). Tanpa izin baru; pakai Storage Access Framework, tidak butuh `READ_EXTERNAL_STORAGE`. |

Tidak ada plugin yang menambah `android.permission.INTERNET` ke manifest rilis.
Cara cek: `flutter build apk --release` lalu lihat
`build/app/intermediates/merged_manifests/release/**/AndroidManifest.xml`
(atau `merged_manifest/release/...` tergantung versi AGP) → tidak boleh ada `INTERNET`.

iOS: share sheet (`UIActivityViewController`) dan pemilih dokumen
(`UIDocumentPickerViewController`) tidak butuh purpose string. Catatan: pod
`file_picker` secara bawaan ikut menautkan picker galeri/musik
(`DKImagePickerController`, API Photos/MediaPlayer) walau app hanya memakai
`FileType.any`. Kalau App Store Connect memperingatkan purpose string yang hilang
(`NSPhotoLibraryUsageDescription` / `NSAppleMusicUsageDescription`), matikan picker
itu di `ios/Podfile` (dibuat Flutter saat build iOS pertama di macOS), di atas
`target 'Runner'`:
```ruby
Pod::PICKER_MEDIA = false
Pod::PICKER_AUDIO = false
```
(lalu `pod install`). Untuk Swift Package Manager opsi ini belum ada; tambahkan
purpose string di `Info.plist` bila diminta reviewer. Catat di tabel iOS di atas.
