// Pipa notifikasi → rekaman & draft (T-33, PRD §7.1). Listener native
// menampung notifikasi aplikasi terpilih di antrean; di sini antrean dikuras
// (saat app jalan, kembali dibuka, dan ada notifikasi baru), lalu:
// - "Rekam notifikasi" nyala → teks mentah disimpan ke notif_records;
// - "Catat otomatis" nyala & terbaca parser → draft (anti-dobel di repo).
// Notifikasi tak terbaca tidak membuat draft maupun transaksi.
import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart' show NotifSource;
import '../../data/providers.dart';
import 'notif_listener_service.dart';
import 'notif_parser.dart';

/// Hasil satu kali proses antrean.
class IngestResult {
  const IngestResult({this.records = 0, this.drafts = 0});
  final int records;
  final int drafts;

  @override
  String toString() => 'IngestResult(rekaman $records, draft $drafts)';
}

/// Pengaturan listener native: paket yang dibaca + sakelar utama.
class NotifListenerConfig {
  const NotifListenerConfig({required this.packages, required this.enabled});

  /// Paket sumber yang aktif, urut nama paket.
  final List<String> packages;

  /// Listener menyimpan notifikasi jika catat otomatis ATAU rekam nyala.
  final bool enabled;

  /// Dari daftar sumber + dua sakelar.
  factory NotifListenerConfig.of(List<NotifSource> sources, {required bool autoCapture, required bool record}) =>
      NotifListenerConfig(
        packages: [
          for (final s in sources)
            if (s.enabled) s.packageName,
        ]..sort(),
        enabled: autoCapture || record,
      );

  @override
  bool operator ==(Object other) =>
      other is NotifListenerConfig && other.enabled == enabled && listEquals(other.packages, packages);

  @override
  int get hashCode => Object.hash(enabled, Object.hashAll(packages));
}

class NotifIngest {
  NotifIngest({required this.listener, required NotifRepository notifs, required SettingsRepository settings})
      : _notifs = notifs,
        _settings = settings;

  final NotifListenerService listener;
  final NotifRepository _notifs;
  final SettingsRepository _settings;
  Future<void> _queue = Future.value();

  bool get isSupported => listener.isSupported;

  /// Kuras antrean native lalu proses.
  Future<IngestResult> drain() async {
    if (!isSupported) return const IngestResult();
    final List<RawNotif> list;
    try {
      list = await listener.drainQueue();
    } catch (e) {
      debugPrint('Kuras antrean notifikasi gagal: $e');
      return const IngestResult();
    }
    return process(list);
  }

  /// Simpan rekaman & draft dari [list]. Diproses berurutan (antre) supaya
  /// panggilan dari resume dan event tidak saling tumpuk.
  Future<IngestResult> process(List<RawNotif> list) {
    final done = Completer<IngestResult>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await _process(list));
      } catch (e) {
        debugPrint('Proses notifikasi gagal: $e');
        done.complete(const IngestResult());
      }
    });
    return done.future;
  }

  Future<IngestResult> _process(List<RawNotif> list) async {
    if (list.isEmpty) return const IngestResult();
    final record = await _settings.getBool(SettingKeys.notifRecordEnabled) ?? false;
    final auto = await _settings.getBool(SettingKeys.autoCaptureEnabled) ?? false;
    var records = 0, drafts = 0;
    for (final n in list) {
      if (record) {
        await _notifs.addRecord(packageName: n.packageName, title: n.title, body: n.body, postedAt: n.postedAt);
        records++;
      }
      if (!auto) continue;
      final parsed = parseNotification(n);
      if (parsed == null) continue;
      try {
        final id = await _notifs.addDraft(
          packageName: n.packageName,
          title: n.title,
          body: n.body,
          postedAt: n.postedAt,
          type: parsed.type,
          amount: parsed.amount,
          counterparty: parsed.counterparty,
        );
        if (id != null) drafts++;
      } on DataException catch (e) {
        debugPrint('Draft notifikasi dilewati: ${e.message}');
      }
    }
    return IngestResult(records: records, drafts: drafts);
  }

  /// Kirim paket & sakelar ke listener native.
  Future<void> syncListener(NotifListenerConfig config) async {
    if (!isSupported) return;
    try {
      await listener.setWatchedPackages(config.packages);
      await listener.setEnabled(config.enabled);
    } catch (e) {
      debugPrint('Atur listener notifikasi gagal: $e');
    }
  }
}

final notifIngestProvider = Provider<NotifIngest>((ref) => NotifIngest(
      listener: ref.watch(notifListenerServiceProvider),
      notifs: ref.watch(notifRepositoryProvider),
      settings: ref.watch(settingsRepositoryProvider),
    ));

/// Pengaturan listener terkini; null selama data masih dimuat.
final notifListenerConfigProvider = Provider<NotifListenerConfig?>((ref) {
  final sources = ref.watch(notifSourcesProvider);
  final auto = ref.watch(settingBoolProvider(SettingKeys.autoCaptureEnabled));
  final record = ref.watch(settingBoolProvider(SettingKeys.notifRecordEnabled));
  if (!sources.hasValue || !auto.hasValue || !record.hasValue) return null;
  return NotifListenerConfig.of(sources.value!, autoCapture: auto.value ?? false, record: record.value ?? false);
});

/// Penggerak pipa: dengarkan sekali di root app
/// (`ref.listenManual(notifIngestRunnerProvider, (_, __) {})`). Kuras antrean
/// sekali saat mulai, ikuti notifikasi baru, dan sinkronkan pengaturan
/// listener setiap sumber/sakelar berubah. Di luar Android tidak melakukan
/// apa-apa. Saat app kembali dibuka, panggil `notifIngestProvider.drain()`.
final notifIngestRunnerProvider = Provider<void>((ref) {
  final ingest = ref.watch(notifIngestProvider);
  if (!ingest.isSupported) return;
  final sub = ingest.listener.onNewNotifications.listen(
    ingest.process,
    onError: (Object e) => debugPrint('Event notifikasi gagal: $e'),
  );
  ref.onDispose(sub.cancel);
  ref.listen<NotifListenerConfig?>(
    notifListenerConfigProvider,
    (_, config) {
      if (config != null) ingest.syncListener(config);
    },
    fireImmediately: true,
  );
  unawaited(ingest.drain());
});
