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
5. Jalankan di HP: `flutter run --flavor lite` atau
   `flutter run --flavor full` untuk mencoba catat otomatis dari notifikasi.
6. Buat APK untuk dipasang sendiri (sideload, lolos Google Play Protect):
   ```
   flutter build apk --flavor lite --release --split-per-abi
   ```
   File ada di `build/app/outputs/flutter-apk/app-arm64-v8a-lite-release.apk`
   (HP modern; `armeabi-v7a` untuk HP lama 32-bit).
   Flavor full (dengan pembaca notifikasi, untuk instal via USB/Play Store):
   `flutter build apk --flavor full --release --target-platform android-arm64`
   → `app-full-release.apk`.
   Catatan: build/run **tanpa** `--flavor` diarahkan ke lite lewat trik di
   `android/app/build.gradle.kts`, tapi jalur itu **belum diuji** — selalu pakai `--flavor`.

### Flavor Android `lite` & `full` (PRD §7.2)
| | `lite` (default) | `full` |
|---|---|---|
| applicationId | `com.taufan.dompetku` | `com.taufan.dompetku` (sama, data aman saat pindah varian) |
| Listener notifikasi (`DompiNotificationListener`) | **tidak ada** (kelas & `<service>` tidak ikut APK) | ada |
| `<queries>` MAIN/LAUNCHER (daftar aplikasi) | tidak ada | ada |
| Izin sensitif (akses notifikasi, SMS, aksesibilitas, `QUERY_ALL_PACKAGES`, overlay, install paket, telepon) | dibuang paksa (`tools:node="remove"` di `src/lite`) | hanya `BIND_NOTIFICATION_LISTENER_SERVICE` di `<service>` |
| Clipboard & Share Sheet | ada | ada |
| Menu "Catat otomatis" | disembunyikan (`appFlavorProvider`) | tampil |

- Dart membaca flavor dari `appFlavor` (`lib/core/app_flavor.dart`); tanpa
  `--flavor` (test, iOS) = lite. Runner notifikasi hanya distart di full.
- `flutter run` / `flutter build apk` **tanpa** `--flavor`: Gradle mematikan
  varian full dan menyalin `app-lite-*.apk` ke nama tanpa flavor supaya tool
  Flutter tetap menemukannya. App bundle (`.aab`) wajib pakai `--flavor`.
- Pindah lite ↔ full: pasang APK lain di atasnya (applicationId & kunci sama) →
  data tetap. Kunci tanda tangan harus sama (lihat `android/key.properties`).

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
| `app/build.gradle.kts` | `flavorDimensions "dist"`, product flavor `lite` (`isDefault`) & `full`, applicationId sama tanpa suffix; build tanpa `--flavor` = lite (varian full dimatikan + APK lite disalin ke nama tanpa flavor) | APK sideload lolos Google Play Protect (Enhanced Fraud Protection Indonesia memblokir sideload yang meminta akses notifikasi) | PRD §7.2 |
| `app/src/main/AndroidManifest.xml` → `app/src/full/AndroidManifest.xml` | `<service .notif.DompiNotificationListener>` & `<queries>` MAIN/LAUNCHER **dipindah** ke flavor full | Lite tanpa listener & tanpa visibilitas daftar aplikasi | PRD §7.2 |
| `app/src/main/kotlin/.../notif/DompiNotificationListener.kt` → `app/src/full/kotlin/...` | Kelas listener hanya dikompilasi di full; `NotifFlavor.kt` per flavor (`src/lite`, `src/full`). Di lite `NotifBridge` tetap terdaftar: izin/available false, antrean & daftar aplikasi kosong, sakelar no-op, `clearAll` tetap menghapus prefs `dompetku_notif` + `notif_queue.jsonl` | Bytecode lite tanpa subclass `NotificationListenerService` | PRD §7.2 |
| `app/src/lite/AndroidManifest.xml` | `tools:node="remove"` untuk `BIND_NOTIFICATION_LISTENER_SERVICE`, `BIND_ACCESSIBILITY_SERVICE`, `READ_SMS`, `RECEIVE_SMS`, `SEND_SMS`, `RECEIVE_MMS`, `READ_PHONE_STATE`, `READ_PHONE_NUMBERS`, `READ_CALL_LOG`, `READ_CONTACTS`, `QUERY_ALL_PACKAGES`, `SYSTEM_ALERT_WINDOW`, `REQUEST_INSTALL_PACKAGES` | Pengaman: library apa pun tidak bisa menyelipkan izin sensitif ke lite. `INTERNET`/`ACCESS_NETWORK_STATE` tetap dibuang di `src/main` | PRD §7.2 |
| `app/src/main/AndroidManifest.xml` | `<activity .capture.ShareReceiverActivity>` (`exported=true`, tanpa tampilan, `Theme.Translucent.NoTitleBar`, `excludeFromRecents`, `noHistory`, `taskAffinity=""`) + intent-filter `ACTION_SEND` `text/plain` & `image/*` | Share Sheet "Catat di Dompetku" (dua flavor). Trampolin: isi disalin di sini (izin URI hanya untuk penerima), lalu MainActivity yang sudah ada dibuka seperti dari ikon (bukan engine Flutter kedua di task aplikasi pengirim). Tanpa izin baru | PRD §7.2 |
| `app/src/main/kotlin/.../capture/` | `CaptureBridge.kt` (MethodChannel `dompetku/capture`: `clipboardPeek`, `clipboardRead`, `takeShares`; EventChannel `dompetku/capture/events`), `ShareReceiverActivity.kt`; `MainActivity` mendaftarkan `CaptureBridge` | Clipboard dicek lewat `getPrimaryClipDescription()` (timestamp API 26+, `EXTRA_IS_SENSITIVE` API 33+) → isi hanya dibaca bila timestamp berubah, jadi toast Android 12+ "menempel dari papan klip" tidak muncul tiap resume. Gambar share disalin ke `cacheDir/dompetku_share_*` (maks 20 MB), dihapus setelah OCR / disapu TempFiles. Keamanan (QA T-39, `SharePolicy.kt`): URI gambar hanya `content://` dari app lain (`file://` & authority berawalan `com.taufan.dompetku` ditolak), dimensi maks 4096×4096 (decode bounds), clipboard hanya `item.text` (tanpa `coerceToText`), penanda `android.content.extra.IS_SENSITIVE` dicek di API 24+. Cek clipboard otomatis hanya di Android (iOS: tombol Tempel). "Hapus semua data" membuang antrean Share & menandai clipboard saat ini sudah dilihat. Tanpa izin baru | PRD §7.2 |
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
| T-33 | `notif/notif_listener_service.dart` (`notifListenerServiceProvider`), parser `notif/notif_parser.dart` | Android **flavor full** saja; lite & iOS `isSupported == false` → sembunyikan menu |
| §7.2 | `capture/capture_service.dart` (`captureServiceProvider`, `captureMessagesProvider`), `capture/text_capture.dart` (`parseCaptureText`), `capture/capture_platform.dart`, `capture/image_text_reader.dart`, `capture/capture_runner.dart` | Clipboard & Share Sheet → draft (sumber semu `dompetku.clipboard` / `dompetku.share`, dompet dipilih saat konfirmasi). Clipboard: Android lewat `CaptureBridge`, iOS/test lewat `Clipboard` Flutter (`hasStrings` dulu). Hash SHA-256 teks terakhir & timestamp clip di tabel `settings` (ikut terhapus "Hapus semua data"). OCR gambar share: ML Kit Latin on-device |

Cek manifest rilis tanpa INTERNET: `flutter build apk --flavor lite --release --split-per-abi`, lalu cari
`INTERNET`, `BIND_NOTIFICATION_LISTENER_SERVICE`, `SMS`, `ACCESSIBILITY`, `QUERY_ALL_PACKAGES` di
`build/app/intermediates/merged_manifests/liteRelease/**/AndroidManifest.xml`
→ tidak boleh ada (INTERNET hanya di build debug/profile). Flavor full:
`merged_manifests/fullRelease/...` harus memuat `DompiNotificationListener`.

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

**Flavor lite & Play Protect (PRD §7.2)**
1. Pasang `app-arm64-v8a-lite-release.apk` lewat file manager (sideload) di HP
   Indonesia dengan Play Protect aktif → terpasang tanpa diblokir.
2. Info aplikasi → Izin: hanya Notifikasi (pengingat). Pengaturan → Akses
   notifikasi: Dompetku **tidak** ada di daftar. Menu "Catat otomatis" tidak ada.
3. Pasang APK full di atasnya (kunci sama) lalu kembali ke lite → data tetap.

**Clipboard (PRD §7.2)**
1. Di app bank, salin teks notifikasi/bukti (mis. "Transfer Rp50.000 ke Budi
   berhasil") → buka Dompetku → masukkan PIN → kartu "Catat transaksi ini?"
   muncul SETELAH layar PIN (tidak di atasnya).
2. Pindah ke app lain lalu kembali tanpa menyalin apa pun → Android 12+ TIDAK
   menampilkan toast "Dompetku menempel dari papan klip" dan kartu tidak muncul
   lagi. Abaikan kartu, salin teks yang sama lagi → tidak ditawarkan lagi.
3. Salin kode OTP / teks promo / teks biasa → tidak ada kartu.

**Share Sheet (PRD §7.2)**
1. Dari WhatsApp/Notes bagikan teks transaksi → pilih "Catat di Dompetku" →
   app yang sudah terbuka (bukan jendela baru) tampil, setelah PIN kartu
   konfirmasi muncul. Tombol Kembali tidak membuka Dompetku kedua.
2. Bagikan screenshot bukti transfer / foto struk dari Galeri → kartu dengan
   nominal hasil OCR. Mode pesawat ON tetap jalan.
3. Bagikan foto tanpa transaksi → snackbar "Dompi nggak nemu transaksi di situ".
4. Dengan app tertutup (swipe dari recent) → share → app terbuka dari awal,
   PIN, lalu kartu muncul (cold start).

**Catat otomatis dari notifikasi (T-33, flavor full saja)**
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

Foto struk (T-45d): sakelar "Sertakan foto struk" (default mati) membuat file
format v2 = SQLite + foto dari `<ApplicationDocuments>/receipts/`, ikut terenkripsi
bila pakai password. Backup tanpa foto tetap format v1 (bisa dibuka app lama).
Pulihkan menulis foto ke `receipts/`, menyesuaikan `photo_path` (NULL kalau foto
tidak ada), lalu menghapus foto yang tidak dirujuk lagi. "Hapus semua data" ikut
menghapus folder `receipts/`. **Tidak ada izin/manifest/Info.plist baru** (folder
dokumen privat app).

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
