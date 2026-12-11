// Jembatan ke listener notifikasi Android (Kotlin, tanpa plugin) — PRD §7.1, T-33.
// iOS/web/desktop/test: no-op (fitur disembunyikan di UI lewat [isSupported]).
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_flavor.dart';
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

  /// Ambil notifikasi yang tertangkap (juga saat app tertutup) TANPA
  /// menghapusnya; urut dari yang terlama, tiap item punya
  /// [RawNotif.queueId]. Hapus dengan [ackQueue] setelah tersimpan di DB.
  /// Item yang sudah 5 kali diambil tanpa di-ack dibuang native.
  Future<List<RawNotif>> peekQueue();

  /// Hapus item antrean yang sudah selesai diproses.
  Future<void> ackQueue(List<int> ids);

  /// Untuk "Hapus semua data": sakelar mati, daftar paket kosong,
  /// SharedPreferences `dompetku_notif` & file `notif_queue.jsonl` dihapus.
  Future<void> clearAll();

  /// Aplikasi terpasang yang punya ikon peluncur, urut nama.
  Future<List<InstalledApp>> getInstalledApps();

  /// Ikon aplikasi PNG 96 px; null kalau tidak ada.
  Future<Uint8List?> getAppIcon(String packageName);

  /// "Ping" ada notifikasi baru di antrean selagi app hidup; isinya diambil
  /// lewat [peekQueue].
  Stream<void> get onQueueChanged;
}

class MethodChannelNotifListenerService implements NotifListenerService {
  /// [supported] false = APK flavor lite: native tanpa listener (semua no-op
  /// kecuali [clearAll] yang tetap membersihkan sisa prefs/antrean).
  MethodChannelNotifListenerService({MethodChannel? channel, EventChannel? events, this.supported = true})
      : _channel = channel ?? const MethodChannel('dompetku/notif'),
        _events = events ?? const EventChannel('dompetku/notif/events');

  final MethodChannel _channel;
  final EventChannel _events;
  Stream<void>? _stream;
  final bool supported;

  @override
  bool get isSupported => supported;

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
  Future<List<RawNotif>> peekQueue() async {
    final list = await _channel.invokeListMethod<Map<Object?, Object?>>('peekQueue') ?? const [];
    return [for (final m in list) RawNotif.fromMap(m)];
  }

  @override
  Future<void> ackQueue(List<int> ids) async {
    if (ids.isEmpty) return;
    await _channel.invokeMethod<void>('ackQueue', {'ids': ids});
  }

  @override
  Future<void> clearAll() => _channel.invokeMethod<void>('clearAll');

  @override
  Future<List<InstalledApp>> getInstalledApps() async {
    final list = await _channel.invokeListMethod<Map<Object?, Object?>>('getInstalledApps') ?? const [];
    return [for (final m in list) InstalledApp.fromMap(m)];
  }

  @override
  Future<Uint8List?> getAppIcon(String packageName) =>
      _channel.invokeMethod<Uint8List>('getAppIcon', {'packageName': packageName});

  @override
  // Event hanya "ping"; isi diambil dari antrean persisten.
  Stream<void> get onQueueChanged => _stream ??= _events.receiveBroadcastStream().map<void>((_) {}).asBroadcastStream();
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
  Future<List<RawNotif>> peekQueue() async => const [];

  @override
  Future<void> ackQueue(List<int> ids) async {}

  @override
  Future<void> clearAll() async {}

  @override
  Future<List<InstalledApp>> getInstalledApps() async => const [];

  @override
  Future<Uint8List?> getAppIcon(String packageName) async => null;

  @override
  Stream<void> get onQueueChanged => const Stream.empty();
}

/// Android asli → MethodChannel (listener hanya di flavor full; di lite
/// `isSupported` false tapi `clearAll` tetap ke native); selain itu no-op.
/// Override di test.
final notifListenerServiceProvider = Provider<NotifListenerService>((ref) {
  if (!kIsWeb && Platform.isAndroid) {
    return MethodChannelNotifListenerService(supported: ref.watch(appFlavorProvider).hasNotificationListener);
  }
  return const NoopNotifListenerService();
});
