// Flavor lite/full (PRD §7.2): listener notifikasi hanya di full; draft
// sumber semu tidak butuh sumber terdaftar, draft aplikasi tetap butuh.
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/capture/capture_service.dart';
import 'package:dompetku/services/notif/notif_ingest.dart';
import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../repositories/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tanpa --flavor (test/iOS) = lite, tanpa listener', () {
    expect(currentAppFlavor(), AppFlavor.lite);
    expect(AppFlavor.lite.hasNotificationListener, isFalse);
    expect(AppFlavor.full.hasNotificationListener, isTrue);
  });

  test('MethodChannel listener di lite: isSupported false, drain tidak memanggil native', () async {
    const channel = MethodChannel('dompetku/notif');
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c.method);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final db = newTestDb();
    addTearDown(db.close);
    final lite = MethodChannelNotifListenerService(supported: false);
    expect(lite.isSupported, isFalse);
    final ingest = NotifIngest(listener: lite, notifs: NotifRepository(db), settings: SettingsRepository(db));
    await ingest.drain();
    await ingest.syncListener(const NotifListenerConfig(packages: ['a'], enabled: true));
    expect(calls, isEmpty);
    // "Hapus semua data" tetap membersihkan sisa native.
    await ingest.clearAll();
    expect(calls, ['clearAll']);
  });

  group('addDraft requireSource', () {
    late AppDatabase db;
    late NotifRepository repo;
    setUp(() {
      db = newTestDb();
      repo = NotifRepository(db);
    });
    tearDown(() => db.close());

    Future<int?> add(String pkg, {bool requireSource = true}) => repo.addDraft(
          packageName: pkg,
          title: 't',
          body: 'Pembayaran Rp10.000 berhasil',
          postedAt: DateTime(2026, 12, 11, 9),
          type: TxType.expense,
          amount: 10000,
          requireSource: requireSource,
        );

    test('paket aplikasi tak terdaftar tetap ditolak', () async {
      expect(await add('com.contoh.bank'), isNull);
    });

    test('sumber semu tanpa sumber terdaftar → draft, dompet kosong', () async {
      final id = await add(kShareSource, requireSource: false);
      expect(id, isNotNull);
      final d = await (db.select(db.notifDrafts)..where((x) => x.id.equals(id!))).getSingle();
      expect(d.walletId, isNull);
      expect(d.packageName, kShareSource);
      expect(isCaptureSource(d.packageName), isTrue);
      expect(isCaptureSource('com.bca.mybca.omni.android'), isFalse);
    });
  });
}
