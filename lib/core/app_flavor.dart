import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Varian build Android.
///
/// - [lite] (default): tanpa pembaca notifikasi supaya lolos Google Play
///   Protect saat sideload. Pengganti: clipboard, tombol "Tempel dari
///   notifikasi", dan Share Sheet.
/// - [full]: dengan pembaca notifikasi (catat otomatis), untuk instal via
///   USB/Play Store.
enum AppFlavor { lite, full }

/// Flavor dari `--flavor` saat build. Tanpa flavor (test, iOS) dianggap lite.
AppFlavor currentAppFlavor() =>
    appFlavor == 'full' ? AppFlavor.full : AppFlavor.lite;

/// Override di test untuk menguji perilaku tiap flavor.
final appFlavorProvider = Provider<AppFlavor>((ref) => currentAppFlavor());

extension AppFlavorX on AppFlavor {
  /// Catat otomatis dari notifikasi hanya ada di flavor full.
  bool get hasNotificationListener => this == AppFlavor.full;
}
