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
| `app/build.gradle.kts` | `isCoreLibraryDesugaringEnabled = true` + `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")` | Wajib untuk `flutter_local_notifications` 20.x (java.time di API < 26); versi sesuai README & build.gradle plugin | T-31 |
| `app/src/main/AndroidManifest.xml` | `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED` | Tampilkan pengingat (Android 13+ minta izin runtime) & jadwalkan ulang setelah HP restart. **Tanpa** `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM`: jadwal pakai `inexactAllowWhileIdle` (bisa telat beberapa menit) | T-31 |
| `app/src/main/AndroidManifest.xml` | `<receiver>` `ScheduledNotificationReceiver` & `ScheduledNotificationBootReceiver` (BOOT_COMPLETED, MY_PACKAGE_REPLACED, QUICKBOOT_POWERON), `exported=false` | Sesuai README `flutter_local_notifications` v20 untuk notifikasi terjadwal | T-31 |
| `app/src/main/res/drawable/ic_stat_dompi.xml` + `res/raw/keep.xml` | Ikon kecil notifikasi monokrom (vektor dompet) + `tools:keep` | Ikon status bar harus siluet putih; dipanggil lewat nama dari Dart jadi dijaga dari resource shrinker rilis | T-31 |
| `app/src/main/AndroidManifest.xml` | `xmlns:tools`; `<uses-permission INTERNET tools:node="remove"/>` & `ACCESS_NETWORK_STATE tools:node="remove"` | ML Kit (`google_mlkit_text_recognition` → `transport-backend-cct`/datatransport) menambah izin jaringan untuk telemetri; dibuang supaya APK rilis 100% offline. Manifest `debug`/`profile` bawaan Flutter tetap punya INTERNET (hot reload) | T-32 |
| — | **Tidak** menambah izin `CAMERA` | `image_picker` memotret lewat aplikasi kamera sistem (`ACTION_IMAGE_CAPTURE`) yang tidak butuh izin. Kalau `CAMERA` dideklarasikan, Android mewajibkan izin itu diberikan dulu (plugin akan memintanya) → dialog izin ekstra tanpa manfaat. Galeri pakai Photo Picker sistem, tanpa izin penyimpanan | T-32 |
| `app/src/main/AndroidManifest.xml` | `<service .notif.DompiNotificationListener>` dengan `android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE"`, `exported=true`, intent-filter `android.service.notification.NotificationListenerService` | Catat otomatis dari notifikasi (PRD §7.1). Hanya sistem yang bisa bind; aktif setelah user mengizinkan "Akses notifikasi" | T-33 |
| `app/src/main/AndroidManifest.xml` | `<queries>` intent `MAIN` + `LAUNCHER` | Daftar aplikasi terpasang berikon peluncur untuk "Pilih aplikasi" (Android 11+ package visibility). Sengaja **bukan** `QUERY_ALL_PACKAGES` | T-33 |
| `app/src/main/kotlin/.../MainActivity.kt` | `configureFlutterEngine` mendaftarkan `NotifBridge` | MethodChannel `dompetku/notif` + EventChannel `dompetku/notif/events` | T-33 |
| `app/src/main/kotlin/.../notif/` | `DompiNotificationListener.kt`, `NotifStore.kt`, `NotifBridge.kt` | Listener ditulis sendiri tanpa plugin. Data: SharedPreferences `dompetku_notif` (sakelar + paket terpilih) dan antrean `filesDir/notif_queue.jsonl` (maks 500 entri, terlama dibuang) — hanya di HP | T-33 |
| `app/src/main/kotlin/.../notif/NotifStore.kt`, `NotifBridge.kt` | `drainQueue` diganti `peekQueue` + `ackQueue(ids)` (entri punya `id` & `attempts`, dibuang setelah 5× diambil tanpa ack) + `clearAll` (hapus prefs `dompetku_notif` + antrean). Bukan perubahan izin/manifest | Notifikasi tidak hilang bila app mati di tengah proses (Q3-2); "Hapus semua data" | Q3-2 |
| — (Dart) | Pengingat pakai `NotificationVisibility.secret`. Bukan perubahan izin/manifest | Nominal tagihan tidak tampil di layar kunci aman (Q3-12) | Q3-12 |

Secure storage Android memakai `encryptedSharedPreferences: true`; data starter lama
dimigrasi otomatis oleh plugin.

### iOS
| File | Perubahan | Alasan | Task |
|---|---|---|---|
| `Runner/Info.plist` | `NSFaceIDUsageDescription` = "Dompetku pakai Face ID buat buka aplikasi tanpa ngetik PIN." | Wajib untuk Face ID (tanpa ini app crash saat minta Face ID) | T-11 |
| `Runner/Info.plist` | `NSCameraUsageDescription` = "Dompetku pakai kamera buat motret struk belanja. Fotonya dibaca di HP aja, nggak dikirim ke mana-mana." | Wajib `image_picker` (kamera) untuk scan struk | T-32 |
| `Runner/Info.plist` | `NSPhotoLibraryUsageDescription` = "Dompetku butuh akses galeri buat milih foto struk. Fotonya dibaca di HP aja, nggak dikirim ke mana-mana." | Wajib `image_picker` (galeri) untuk scan struk | T-32 |
| `Runner/AppDelegate.swift` | `UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate` (+ `import UserNotifications`) | Sesuai README `flutter_local_notifications`: pengingat tetap tampil saat app terbuka | T-31 |

### Pengingat, scan struk, export, catat otomatis (M3)
Service di `lib/services/` (semua punya interface + implementasi no-op untuk
web/desktop/test, pilih lewat provider):

| Task | Service | Catatan |
|---|---|---|
| T-31 | `reminders/reminder_service.dart` (`reminderServiceProvider`) | Jadwal = instan absolut (`tz.TZDateTime.from(lokal, tz.UTC)`), satu kali, H-3 & hari H jam 09.00, maks 60 terjadwal. Tanpa `flutter_timezone`. `syncAll` membatalkan pengingat *terjadwal* saja (notifikasi yang sudah tampil tidak hilang) |
| T-32 | `ocr/receipt_scanner.dart` (`receiptScannerProvider`) | ML Kit Text Recognition **Latin on-device** (model ikut di APK, tidak diunduh). Foto disalin plugin ke cache lalu dihapus setelah dibaca |
| T-35 | `export/export_service.dart` (`exportServiceProvider`) | File di folder temporer app → share sheet (`shareGatewayProvider`). PDF memakai font Lexend dari aset (tanpa unduh font) |
| T-33 | `notif/notif_listener_service.dart` (`notifListenerServiceProvider`), parser `notif/notif_parser.dart` | Android saja; iOS no-op (`isSupported == false` → sembunyikan menu) |

Cek manifest rilis tanpa INTERNET: `flutter build apk --release`, lalu cari
`INTERNET` di `build/app/intermediates/merged_manifests/release/**/AndroidManifest.xml`
→ tidak boleh ada (yang tersisa hanya di build debug/profile).

#### Uji manual di HP (Android)
**Pengingat (T-31)**
1. Buka app pertama kali di Android 13+ → dialog izin notifikasi muncul saat
   pengingat diaktifkan; pilih *Izinkan*.
2. Buat tagihan rutin / utang / dompet paylater berutang dengan jatuh tempo
   **besok lusa + 1** (H-3 = hari ini belum lewat jam 09.00) atau ubah jam HP
   ke 08.58 → tunggu notifikasi "… jatuh tempo 3 hari lagi" sekitar 09.00
   (boleh telat beberapa menit karena inexact).
3. Restart HP sebelum jam pengingat → notifikasi tetap muncul (boot receiver).
4. Matikan sakelar pengingat di Akun → tidak ada notifikasi lagi.

**Scan struk (T-32)**
1. Catat → Scan struk → Kamera: foto struk Indomaret/Alfamart → nominal &
   nama toko terisi. Ulangi dari Galeri.
2. Mode pesawat ON → scan tetap berhasil (bukti on-device).
3. iOS: dialog izin kamera/galeri memakai teks Bahasa Indonesia di atas.

**Export (T-35)**
1. Akun → Export, pilih 1–31 Des → CSV / Excel / PDF → share sheet terbuka
   dengan nama `dompetku_2026-12-01_2026-12-31.*`.
2. Buka CSV di Excel/Sheets: huruf "—" dan "Rp" benar (UTF-8 BOM), catatan
   berkoma tetap satu sel. Excel punya sheet "Transaksi" & "Ringkasan". PDF
   memakai font Lexend dan nominal `Rp 25.000`.

**Catat otomatis dari notifikasi (T-33)**
1. Akun → Catat otomatis → *Izinkan akses notifikasi* → Pengaturan sistem
   "Akses notifikasi" terbuka → aktifkan **Dompetku — catat otomatis**.
   (Android 13+: kalau tombolnya abu-abu "Setelan terbatas", buka Info
   aplikasi Dompetku → menu ⋮ → *Izinkan setelan terbatas* dulu; ini terjadi
   kalau APK dipasang manual, bukan dari Play Store.)
2. Pilih aplikasi (mis. myBCA, SeaBank) dari daftar aplikasi terpasang.
3. Kirim notifikasi uji yang asli: transfer kecil (mis. Rp 10.000) antar
   rekening sendiri ke bank/e-wallet yang dipilih, atau bayar QRIS kecil.
   Untuk developer: notifikasi dari `adb shell cmd notification post ...`
   berasal dari paket `com.android.shell` yang tidak punya ikon peluncur,
   jadi tidak bisa dipilih di daftar; pakai build debug dan panggil
   `setWatchedPackages(['com.android.shell'])` sementara, lalu
   `adb shell cmd notification post -S bigtext -t "Transfer Masuk" uji1 "Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD pada 23 Jun 2025 10:09"`.
4. Dengan app terbuka → kartu draft muncul segera. Dengan app ditutup
   (swipe dari recent) → kirim notifikasi lagi → buka app → draft tetap ada
   (antrean `notif_queue.jsonl`).
5. Notifikasi dari aplikasi yang TIDAK dipilih, promo, atau OTP → tidak ada
   draft.
6. Matikan sakelar catat otomatis → notifikasi berikutnya diabaikan.
7. Beberapa merek (Xiaomi/Oppo/Vivo) mematikan listener di latar: izinkan
   *Mulai otomatis* & set baterai "Tanpa batasan" untuk Dompetku.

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
