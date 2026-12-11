// Penggerak catat dari clipboard & Share Sheet (PRD §7.2). Distart sekali
// dari root app (main.dart):
// - clipboard dicek saat app dibuka & kembali ke depan, SETELAH tidak
//   terkunci (kartu tidak pernah muncul di atas layar PIN) — Android saja;
// - item Share diambil dari native saat mulai / ada ping / resumed, lalu
//   diproses setelah tidak terkunci. Gambar ditahan dari sapuan TempFiles
//   sampai selesai dibaca.
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb, visibleForTesting;
import 'package:flutter/widgets.dart' show Listenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/lock/app_lock_controller.dart';
import '../temp_files.dart';
import 'capture_platform.dart';
import 'capture_service.dart';

class CaptureRunner {
  CaptureRunner({
    required DefaultCaptureService service,
    required CapturePlatform platform,
    required TempFiles tempFiles,
    required bool Function() isLocked,
    required Listenable lockChanges,
    this.autoClipboard = true,
  })  : _service = service,
        _platform = platform,
        _files = tempFiles,
        _isLocked = isLocked,
        _lockChanges = lockChanges;

  final DefaultCaptureService _service;
  final CapturePlatform _platform;
  final TempFiles _files;
  final bool Function() _isLocked;
  final Listenable _lockChanges;

  /// Cek clipboard otomatis (Android saja). iOS memunculkan prompt izin
  /// tempel tiap baca → di iOS cukup tombol "Tempel" di layar Catat.
  final bool autoClipboard;

  final _pending = <SharedItem>[];
  final _claimedAtStart = Completer<void>();
  StreamSubscription<void>? _sub;
  bool _wasLocked = true;
  bool _started = false;
  Future<void> _running = Future.value();

  /// Selesai setelah antrean Share awal (cold start lewat Share) diambil
  /// dari native → aman menyapu folder cache.
  Future<void> get sharesClaimed => _claimedAtStart.future;

  /// Item Share yang menunggu app tidak terkunci.
  @visibleForTesting
  List<SharedItem> get pendingShares => List.unmodifiable(_pending);

  void start() {
    if (_started) return;
    _started = true;
    _wasLocked = _isLocked();
    _lockChanges.addListener(_onLockChanged);
    _sub = _platform.onShare.listen(
      (_) => _claimAndRun(),
      onError: (Object e) => debugPrint('Event share gagal: $e'),
    );
    unawaited(_claimShares().whenComplete(() {
      if (!_claimedAtStart.isCompleted) _claimedAtStart.complete();
      _runIfUnlocked();
    }));
  }

  /// Panggil saat app kembali ke depan (setelah auto-lock dievaluasi).
  void onResumed() => _claimAndRun();

  void _onLockChanged() {
    final locked = _isLocked();
    final unlocked = _wasLocked && !locked;
    _wasLocked = locked;
    if (unlocked) _runIfUnlocked();
  }

  void _claimAndRun() {
    unawaited(_claimShares().whenComplete(_runIfUnlocked));
  }

  Future<void> _claimShares() async {
    try {
      final items = await _platform.takeShares();
      for (final item in items) {
        if (item.type == SharedItemType.image) _files.hold(item.path!);
      }
      _pending.addAll(items);
    } catch (e) {
      debugPrint('Ambil antrean share gagal: $e');
    }
  }

  /// Jalankan cek clipboard + proses Share bila tidak terkunci. Berurutan.
  Future<void> _runIfUnlocked() => _running = _running.then((_) async {
        try {
          if (_isLocked()) return;
          if (autoClipboard) await _service.checkClipboard();
          if (_pending.isEmpty || _isLocked()) return;
          final items = List.of(_pending);
          _pending.clear();
          await _service.processShares(items);
        } catch (e) {
          debugPrint('Proses clipboard/share gagal: $e');
        }
      });

  /// "Hapus semua data": buang antrean Share (native & yang menunggu buka
  /// kunci) beserta file gambarnya, lepas tahanan TempFiles. Tidak melempar.
  Future<void> clearAll() async {
    final items = <SharedItem>[..._pending];
    _pending.clear();
    try {
      items.addAll(await _platform.takeShares());
    } catch (e) {
      debugPrint('Kosongkan antrean share gagal: $e');
    }
    for (final item in items) {
      if (item.type == SharedItemType.image) await _files.delete(item.path!);
    }
    _files.releaseAll();
  }

  /// Setelah DB dikosongkan: clipboard saat ini dianggap sudah dilihat.
  Future<void> rememberClipboard() async {
    if (autoClipboard) await _service.markClipboardSeen();
  }

  void dispose() {
    _lockChanges.removeListener(_onLockChanged);
    _sub?.cancel();
  }
}

/// Satu-satunya runner; distart dari root app.
final captureRunnerProvider = Provider<CaptureRunner>((ref) {
  final lock = ref.watch(appLockProvider);
  final runner = CaptureRunner(
    service: ref.watch(defaultCaptureServiceProvider),
    platform: ref.watch(capturePlatformProvider),
    tempFiles: ref.watch(tempFilesProvider),
    isLocked: () => lock.isLocked,
    lockChanges: lock,
    autoClipboard: !kIsWeb && Platform.isAndroid,
  );
  ref.onDispose(runner.dispose);
  return runner;
});
