// Layanan pengingat lokal (flutter_local_notifications) — PRD §7, T-31.
// Semua notifikasi dijadwalkan di HP; tidak ada jaringan.
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_planner.dart';

export 'reminder_planner.dart';

abstract interface class ReminderService {
  /// Siapkan plugin & data zona waktu. Aman dipanggil berkali-kali.
  Future<void> initialize();

  /// Minta izin tampil notifikasi (Android 13+ POST_NOTIFICATIONS, iOS alert).
  /// true = boleh tampil.
  Future<bool> requestPermission();

  /// Batalkan semua pengingat terjadwal lalu jadwalkan ulang dari [items]
  /// (H-3 & hari H jam 09.00). Panggil setiap data tagihan/utang/paylater
  /// berubah dan saat app dibuka.
  Future<void> syncAll(List<DueItem> items);

  /// Batalkan semua pengingat terjadwal (mis. sakelar pengingat dimatikan,
  /// atau "Hapus semua data"), termasuk pengingat yang sedang tampil di
  /// panel notifikasi.
  Future<void> cancelAll();
}

/// Batas notifikasi terjadwal sekaligus (iOS maksimal 64 pending).
const maxScheduledReminders = 60;

/// Implementasi nyata untuk Android & iOS.
class LocalNotificationReminderService implements ReminderService {
  LocalNotificationReminderService({FlutterLocalNotificationsPlugin? plugin, DateTime Function()? clock})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _clock = clock ?? DateTime.now;

  final FlutterLocalNotificationsPlugin _plugin;
  final DateTime Function() _clock;
  Future<void>? _init;

  static const _channelId = 'pengingat_tagihan';

  /// Detail notifikasi pengingat (Q3-12). Isi memuat nominal, jadi di
  /// Android dipakai `secret`: tidak tampil sama sekali di layar kunci yang
  /// aman (PIN/pola/sidik jari) — baru terlihat setelah HP dibuka.
  /// `private` tidak dipakai karena tanpa `publicVersion` (belum didukung
  /// plugin) isinya tetap tampil bila user mengizinkan "konten sensitif"
  /// di layar kunci. iOS: pratinjau di layar kunci mengikuti setelan
  /// "Tampilkan Pratinjau" milik user.
  static const notificationDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Pengingat tagihan',
      channelDescription: 'Pengingat H-3 dan hari H tagihan, utang, dan paylater',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_dompi',
      visibility: NotificationVisibility.secret,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> initialize() => _init ??= _doInit();

  Future<void> _doInit() async {
    // Zona waktu tidak perlu diketahui: jadwal disimpan sebagai instan
    // absolut (UTC) hasil konversi DateTime lokal.
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_dompi'),
        // Izin iOS diminta lewat requestPermission(), bukan saat init.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      // Android < 13 tidak butuh izin runtime → plugin mengembalikan true.
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    }
    return false;
  }

  @override
  Future<void> syncAll(List<DueItem> items) async {
    await initialize();
    // Hanya yang terjadwal; notifikasi yang sudah tampil tidak ikut hilang.
    await _plugin.cancelAllPendingNotifications();
    final plans = planReminders(items, _clock()).take(maxScheduledReminders);
    for (final p in plans) {
      await _plugin.zonedSchedule(
        id: p.id,
        scheduledDate: tz.TZDateTime.from(p.when, tz.UTC),
        notificationDetails: notificationDetails,
        // Tidak perlu izin exact alarm; boleh meleset beberapa menit.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: p.title,
        body: p.body,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await initialize();
    // Terjadwal + yang sudah tampil (isinya memuat nominal).
    await _plugin.cancelAll();
  }
}

/// Untuk web/desktop/test: tidak melakukan apa-apa.
class NoopReminderService implements ReminderService {
  const NoopReminderService();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> syncAll(List<DueItem> items) async {}

  @override
  Future<void> cancelAll() async {}
}

/// Android & iOS asli → implementasi nyata; selain itu (termasuk `flutter
/// test` di desktop) → no-op. Override di test dengan service palsu.
final reminderServiceProvider = Provider<ReminderService>((ref) {
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    return LocalNotificationReminderService();
  }
  return const NoopReminderService();
});
