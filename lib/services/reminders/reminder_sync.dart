// Penghubung data jatuh tempo ↔ ReminderService (T-31): saat sakelar
// "Pengingat tagihan" nyala, setiap perubahan item jatuh tempo (tagihan,
// utang, paylater) dijadwalkan ulang; sakelar mati → semua dibatalkan.
import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart' as data show DueKind, DueSource;
import '../../data/providers.dart' show SettingKeys, dueItemsProvider, settingBoolProvider;
import 'reminder_service.dart';

/// Peta [data.DueSource] (lapisan data) → [DueItem] (lapisan pengingat).
DueItem dueItemFromSource(data.DueSource s) => DueItem(
      key: s.key,
      title: s.title,
      amount: s.amount,
      dueDate: s.dueDate,
      kind: switch (s.kind) {
        data.DueKind.bill => DueKind.bill,
        data.DueKind.debt => DueKind.debt,
        data.DueKind.paylater => DueKind.paylater,
      },
    );

/// Penjadwal ulang dengan jeda (debounce) supaya perubahan beruntun (mis.
/// impor/backup) cuma memicu satu sinkronisasi. Panggilan ke service
/// diantrikan berurutan; error dicatat lalu diabaikan.
class ReminderSync {
  ReminderSync(this._service, {this.debounce = const Duration(milliseconds: 600)});

  final ReminderService _service;
  final Duration debounce;

  Timer? _timer;
  Future<void> _queue = Future.value();

  /// Daftar terakhir yang dikirim; null = belum pernah / sesudah dimatikan
  /// dikirim kosong lewat [disable].
  List<data.DueSource>? _last;
  bool? _enabled;

  /// Jadwalkan ulang dari [items] setelah [debounce].
  void schedule(List<data.DueSource> items) {
    _enabled = true;
    _timer?.cancel();
    if (debounce == Duration.zero) {
      _push(items);
    } else {
      _timer = Timer(debounce, () => _push(items));
    }
  }

  void _push(List<data.DueSource> items) {
    if (_enabled != true) return;
    if (_last != null && listEquals(_last!, items)) return;
    _last = List.of(items);
    final mapped = [for (final s in items) dueItemFromSource(s)];
    _enqueue(() => _service.syncAll(mapped));
  }

  /// Sakelar mati: batalkan semua pengingat terjadwal (sekali per perubahan).
  void disable() {
    _timer?.cancel();
    if (_enabled == false) return;
    _enabled = false;
    _last = null;
    _enqueue(() => _service.syncAll(const []));
  }

  void _enqueue(Future<void> Function() task) {
    _queue = _queue.then((_) async {
      try {
        await task();
      } catch (e) {
        debugPrint('Sinkron pengingat gagal: $e');
      }
    });
  }

  /// Tunggu semua sinkronisasi yang sudah diantrikan selesai (test).
  Future<void> idle() => _queue;

  void dispose() => _timer?.cancel();
}

/// Satu [ReminderSync] per app. Override di test (mis. debounce nol).
final reminderSyncProvider = Provider<ReminderSync>((ref) {
  final sync = ReminderSync(ref.watch(reminderServiceProvider));
  ref.onDispose(sync.dispose);
  return sync;
});

/// Penggerak sinkronisasi: dengarkan sekali di root app
/// (`ref.listenManual(reminderSyncRunnerProvider, (_, __) {})`).
/// Item jatuh tempo hanya dipantau selama sakelar nyala.
final reminderSyncRunnerProvider = Provider<void>((ref) {
  final sync = ref.watch(reminderSyncProvider);
  final setting = ref.watch(settingBoolProvider(SettingKeys.billReminderEnabled));
  if (!setting.hasValue) return; // masih memuat
  if (setting.value != true) {
    sync.disable();
    return;
  }
  ref.listen<AsyncValue<List<data.DueSource>>>(
    dueItemsProvider,
    (_, next) {
      final items = next.valueOrNull;
      if (items != null) sync.schedule(items);
    },
    fireImmediately: true,
  );
});
