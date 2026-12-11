// Pipa notifikasi → rekaman & draft (T-33, PRD §7.1). Listener native
// menampung notifikasi aplikasi terpilih di antrean persisten (teks mentah);
// di sini antrean diambil (saat app jalan, kembali dibuka, dan ada
// notifikasi baru), diproses, lalu item yang selesai di-ack (Q3-2):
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
  const IngestResult({this.records = 0, this.drafts = 0, this.failed = 0, this.doneIds = const []});
  final int records;
  final int drafts;

  /// Item yang gagal diproses (tidak di-ack → dicoba lagi lain kali).
  final int failed;

  /// `queueId` item yang selesai (berhasil disimpan, dilewati, atau
  /// duplikat) → boleh dihapus dari antrean native.
  final List<int> doneIds;

  @override
  String toString() => 'IngestResult(rekaman $records, draft $drafts, gagal $failed)';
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

  /// Ambil antrean native (tanpa menghapus), proses, lalu ack item yang
  /// selesai. Item gagal / app mati sebelum ack → tetap di antrean dan
  /// diproses lagi berikutnya (anti-dobel di repository; native membuang
  /// item setelah 5 kali percobaan). Berurutan dengan [process].
  Future<IngestResult> drain() {
    if (!isSupported) return Future.value(const IngestResult());
    return _serial(() async {
      final List<RawNotif> list;
      try {
        list = await listener.peekQueue();
      } catch (e) {
        debugPrint('Ambil antrean notifikasi gagal: $e');
        return const IngestResult();
      }
      final r = await _process(list);
      try {
        await listener.ackQueue(r.doneIds);
      } catch (e) {
        // Tidak di-ack → diproses ulang nanti tanpa dobel.
        debugPrint('Ack antrean notifikasi gagal: $e');
      }
      return r;
    });
  }

  /// Simpan rekaman & draft dari [list] (tanpa ack). Diproses berurutan
  /// (antre) supaya panggilan dari resume dan event tidak saling tumpuk.
  Future<IngestResult> process(List<RawNotif> list) => _serial(() => _process(list));

  /// Untuk "Hapus semua data": listener native dimatikan & dibersihkan
  /// (sakelar mati, paket kosong, prefs & antrean dihapus) lalu rekaman
  /// teks mentah di DB dihapus. Setting catat/rekam di DB tetap urusan
  /// pemanggil (kalau masih nyala, runner akan menyalakan listener lagi).
  Future<void> clearAll() => _serial(() async {
        try {
          await listener.clearAll();
        } catch (e) {
          debugPrint('Bersihkan listener notifikasi gagal: $e');
        }
        await _notifs.clearRecords();
      });

  Future<T> _serial<T>(Future<T> Function() work) {
    final done = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await work());
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    return done.future;
  }

  Future<IngestResult> _process(List<RawNotif> list) async {
    if (list.isEmpty) return const IngestResult();
    final bool record;
    final bool auto;
    try {
      record = await _settings.getBool(SettingKeys.notifRecordEnabled) ?? false;
      auto = await _settings.getBool(SettingKeys.autoCaptureEnabled) ?? false;
    } catch (e) {
      debugPrint('Baca pengaturan notifikasi gagal: $e');
      return IngestResult(failed: list.length);
    }
    var records = 0, drafts = 0, failed = 0;
    final done = <int>[];
    for (final n in list) {
      // try/catch per item: satu item gagal tidak menghentikan sisanya.
      try {
        if (record) {
          await _notifs.addRecord(packageName: n.packageName, title: n.title, body: n.body, postedAt: n.postedAt);
          records++;
        }
        if (auto) {
          final parsed = parseNotification(n);
          if (parsed != null) {
            try {
              final id = await _notifs.addDraft(
                packageName: n.packageName,
                title: n.title,
                body: n.body,
                postedAt: n.postedAt,
                type: parsed.type,
                amount: parsed.amount,
                counterparty: parsed.counterparty,
                key: n.key,
              );
              if (id != null) drafts++;
            } on DataException catch (e) {
              // Data tidak valid → tidak akan berhasil walau diulang.
              debugPrint('Draft notifikasi dilewati: ${e.message}');
            }
          }
        }
        if (n.queueId != null) done.add(n.queueId!);
      } catch (e) {
        failed++;
        debugPrint('Proses notifikasi gagal (dicoba lagi nanti): $e');
      }
    }
    return IngestResult(records: records, drafts: drafts, failed: failed, doneIds: done);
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
  final sub = ingest.listener.onQueueChanged.listen(
    (_) => ingest.drain(),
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
