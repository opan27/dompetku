import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app_router.dart';
import 'core/app_flavor.dart';
import 'core/theme.dart';
import 'data/providers.dart';
import 'features/lock/app_lock_controller.dart';
import 'services/capture/capture_runner.dart';
import 'services/notif/notif_ingest.dart';
import 'services/ocr/receipt_photo_sweeper.dart';
import 'services/reminders/reminder_sync.dart';
import 'services/temp_files.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id');
  runApp(const ProviderScope(child: DompetkuApp()));
}

/// Root app. Juga memantau siklus hidup app:
/// - saat kembali dibuka (resumed), tanggal "hari ini" dibaca ulang karena
///   Timer tengah malam bisa terlewat selama app di background;
/// - auto-lock: di background ≥ 60 dtk → kunci lagi ([AppLockController]);
/// - sinkron pengingat tagihan & pipa notifikasi → draft (flavor full saja)
///   berjalan selama app hidup; saat resumed, antrean notifikasi dikuras;
/// - catat dari clipboard & Share Sheet (dua flavor) setelah tidak terkunci;
/// - saat dibuka, file sementara milik app di cache disapu (setelah gambar
///   Share yang masih menunggu ditahan);
/// - saat dibuka, foto struk yatim (≥ 10 menit, tidak dirujuk DB) disapu.
class DompetkuApp extends ConsumerStatefulWidget {
  const DompetkuApp({super.key});

  @override
  ConsumerState<DompetkuApp> createState() => _DompetkuAppState();
}

class _DompetkuAppState extends ConsumerState<DompetkuApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Penggerak latar: pengingat jatuh tempo (T-31) & catat otomatis (T-33).
    ref.listenManual(reminderSyncRunnerProvider, (_, __) {});
    // Flavor lite tidak punya listener notifikasi (PRD §7.2).
    if (ref.read(appFlavorProvider).hasNotificationListener) {
      ref.listenManual(notifIngestRunnerProvider, (_, __) {});
    }
    // Clipboard & Share Sheet (PRD §7.2).
    final capture = ref.read(captureRunnerProvider)..start();
    // Cadangan: sisa file export/backup/rekaman dari sesi yang mati sebelum
    // sempat dihapus. Ditunggu sampai gambar Share awal ditahan.
    capture.sharesClaimed.whenComplete(() => ref.read(tempFilesProvider).sweep());
    // Foto struk yatim (app mati saat undo hapus / OCR). Latar, tidak
    // memblokir UI; run() tidak pernah melempar.
    unawaited(ref.read(receiptPhotoSweeperProvider).run());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref.read(appLockProvider).handleLifecycle(state);
    if (state == AppLifecycleState.resumed) {
      ref.read(todayProvider.notifier).refresh();
      if (ref.read(appFlavorProvider).hasNotificationListener) {
        ref.read(notifIngestProvider).drain();
      }
      ref.read(captureRunnerProvider).onResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Dompetku',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
