// Controller Catat otomatis: tebak dompet dari nama aplikasi, export
// rekaman ke .txt + share, rekaman kosong, restore sumber.
import 'dart:io';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/auto_capture/auto_capture_controller.dart';
import 'package:dompetku/services/backup_gateways.dart';
import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auto_capture_test_utils.dart';

WalletWithBalance _w(int id, String name) => WalletWithBalance(
    Wallet(id: id, name: name, kind: WalletKind.bank, initialBalance: 0, color: '#CFE6FF', archived: false), 0);

void main() {
  test('guessWalletFor: nama dompet di label aplikasi, terpanjang menang', () {
    final wallets = [_w(1, 'Cash'), _w(2, 'BCA'), _w(3, 'SeaBank'), _w(4, 'Bank'), _w(5, 'Go')];
    expect(guessWalletFor('myBCA', wallets), 2);
    expect(guessWalletFor('SeaBank', wallets), 3);
    expect(guessWalletFor('Gojek', wallets), isNull, reason: 'nama < 3 huruf diabaikan');
    expect(guessWalletFor('Shopee', wallets), isNull);
  });

  test('sourceWalletLine', () {
    final wallets = [_w(2, 'BCA')];
    const src = NotifSource(packageName: 'p', appLabel: 'myBCA', enabled: true);
    expect(sourceWalletLine(src, wallets), 'Belum dipetakan ke dompet');
    expect(sourceWalletLine(src.copyWith(walletId: const Value(2)), wallets), 'Masuk ke dompet BCA');
    expect(sourceWalletLine(src.copyWith(walletId: const Value(9)), wallets), contains('nggak ada'));
  });

  group('exportRecords', () {
    late AppDatabase db;
    late ProviderContainer c;
    late FakeShare share;
    late Directory dir;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      share = FakeShare();
      dir = await Directory.systemTemp.createTemp('dompetku_test_');
      c = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 8, 9, 5)),
        notifListenerServiceProvider.overrideWithValue(FakeNotifListener()),
        shareGatewayProvider.overrideWithValue(share),
        notifTempDirProvider.overrideWithValue(() async => dir),
      ]);
    });
    tearDown(() async {
      c.dispose();
      await db.close();
      await dir.delete(recursive: true);
    });

    test('kosong → pesan, tanpa share', () async {
      final msg = await c.read(autoCaptureControllerProvider).exportRecords();
      expect(msg, 'Belum ada rekaman buat di-export.');
      expect(share.shared, isEmpty);
    });

    test('ada rekaman → file .txt berisi teks mentah lalu dibagikan', () async {
      await addRecords(c, 2);
      final msg = await c.read(autoCaptureControllerProvider).exportRecords();
      expect(msg, 'Rekaman berhasil dibagikan.');
      final path = share.shared.single;
      expect(path, endsWith('dompetku_rekaman_notif_20261208_0905.txt'));
      final text = await File(path).readAsString();
      expect(text, contains('Paket: id.dana'));
      expect(text, contains('Kamu dapat Rp 1.000 #1'));
    });

    test('restoreSource: dompet terhapus → kembali tanpa pemetaan', () async {
      final ctrl = c.read(autoCaptureControllerProvider);
      const s = NotifSource(packageName: 'id.dana', appLabel: 'DANA', walletId: 999, enabled: true);
      await ctrl.restoreSource(s);
      final row = await (db.select(db.notifSources)..where((x) => x.packageName.equals('id.dana'))).getSingle();
      expect(row.walletId, isNull);
      expect(row.appLabel, 'DANA');
    });
  });
}
