// Jembatan ke listener notifikasi Android (Kotlin, tanpa plugin) — PRD §7.1, T-33.
// iOS/web/desktop/test: no-op (fitur disembunyikan di UI lewat [isSupported]).
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'notif_models.dart';

export 'notif_models.dart';

abstract interface class NotifListenerService {
  /// false di luar Android → sembunyikan menu "Catat otomatis".
  bool get isSupported;

  /// Akses notifikasi sudah diizinkan user di Pengaturan sistem?
  Future<bool> isPermissionGranted();

  /// Buka layar Pengaturan "Akses notifikasi".
  Future<void> openPermissionSettings();

  /// Paket aplikasi yang notifikasinya dibaca. Paket lain diabaikan tanpa
  /// disimpan.
  Future<void> setWatchedPackages(List<String> packages);

  /// Sakelar utama catat otomatis; false = listener tidak menyimpan apa pun.
  Future<void> setEnabled(bool enabled);

  /// Ambil semua notifikasi yang tertangkap (juga saat app tertutup) lalu
  /// kosongkan antrean. Urut dari yang terlama.
  Future<List<RawNotif>> drainQueue();

  /// Aplikasi terpasang yang punya ikon peluncur, urut nama.
  Future<List<InstalledApp>> getInstalledApps();

  /// Ikon aplikasi PNG 96 px; null kalau tidak ada.
  Future<Uint8List?> getAppIcon(String packageName);

  /// Notifikasi baru selagi app hidup (antrean langsung dikuras).
  Stream<List<RawNotif>> get onNewNotifications;
}

class MethodChannelNotifListenerService implements NotifListenerService {
  MethodChannelNotifListenerService({MethodChannel? channel, EventChannel? events})
      : _channel = channel ?? const MethodChannel('dompetku/notif'),
        _events = events ?? const EventChannel('dompetku/notif/events');

  final MethodChannel _channel;
  final EventChannel _events;
  Stream<List<RawNotif>>? _stream;

  @override
  bool get isSupported => true;

  @override
  Future<bool> isPermissionGranted() async => await _channel.invokeMethod<bool>('isPermissionGranted') ?? false;

  @override
  Future<void> openPermissionSettings() => _channel.invokeMethod<void>('openPermissionSettings');

  @override
  Future<void> setWatchedPackages(List<String> packages) =>
      _channel.invokeMethod<void>('setWatchedPackages', {'packages': packages});

  @override
  Future<void> setEnabled(bool enabled) => _channel.invokeMethod<void>('setEnabled', {'enabled': enabled});

  @override
  Future<List<RawNotif>> drainQueue() async {
    final list = await _channel.invokeListMethod<Map<Object?, Object?>>('drainQueue') ?? const [];
    return [for (final m in list) RawNotif.fromMap(m)];
  }

  @override
  Future<List<InstalledApp>> getInstalledApps() async {
    final list = await _channel.invokeListMethod<Map<Object?, Object?>>('getInstalledApps') ?? const [];
    return [for (final m in list) InstalledApp.fromMap(m)];
  }

  @override
  Future<Uint8List?> getAppIcon(String packageName) =>
      _channel.invokeMethod<Uint8List>('getAppIcon', {'packageName': packageName});

  @override
  Stream<List<RawNotif>> get onNewNotifications => _stream ??= _events
      .receiveBroadcastStream()
      // Event hanya "ping"; isi diambil dari antrean persisten.
      .asyncMap((_) => drainQueue())
      .where((l) => l.isNotEmpty)
      .asBroadcastStream();
}

/// Non-Android: tidak melakukan apa-apa.
class NoopNotifListenerService implements NotifListenerService {
  const NoopNotifListenerService();

  @override
  bool get isSupported => false;

  @override
  Future<bool> isPermissionGranted() async => false;

  @override
  Future<void> openPermissionSettings() async {}

  @override
  Future<void> setWatchedPackages(List<String> packages) async {}

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Future<List<RawNotif>> drainQueue() async => const [];

  @override
  Future<List<InstalledApp>> getInstalledApps() async => const [];

  @override
  Future<Uint8List?> getAppIcon(String packageName) async => null;

  @override
  Stream<List<RawNotif>> get onNewNotifications => const Stream.empty();
}

/// Android asli → MethodChannel; selain itu no-op. Override di test.
final notifListenerServiceProvider = Provider<NotifListenerService>((ref) {
  if (!kIsWeb && Platform.isAndroid) return MethodChannelNotifListenerService();
  return const NoopNotifListenerService();
});
