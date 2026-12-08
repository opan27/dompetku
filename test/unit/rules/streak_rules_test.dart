// T-05 — Streak (PRD §5): "jumlah hari berturut-turut (sampai hari ini atau
// kemarin) yang punya ≥ 1 transaksi". Dipakai di Tersimpan (§6.5) & Akun
// (§6.11). Melengkapi business_rules_test.dart: fokus kasus batas.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repositories/test_db.dart';

void main() {
  group('PRD §5 streak (fungsi murni)', () {
    final today = DateTime(2026, 3, 10, 9);
    DateTime day(int d, [int h = 12]) => DateTime(2026, 3, d, h);

    test('hari ini sudah mencatat → hari ini ikut dihitung', () {
      expect(computeStreak([day(10), day(9), day(8)], today), 3);
    });

    test('hari ini belum mencatat → streak dari kemarin tetap utuh', () {
      // Tafsiran "sampai hari ini atau kemarin": streak belum putus sampai
      // hari ini berakhir.
      expect(computeStreak([day(9), day(8)], today), 2);
    });

    test('kemarin & hari ini kosong → 0 walau sebelumnya panjang', () {
      expect(computeStreak([day(8), day(7), day(6)], today), 0);
    });

    test('celah satu hari memutus streak', () {
      // 10, 9, (8 kosong), 7, 6 → hanya 2.
      expect(computeStreak([day(10), day(9), day(7), day(6)], today), 2);
      // Hari ini kosong, kemarin ada, celah di 8.
      expect(computeStreak([day(9), day(7)], today), 1);
    });

    test('banyak transaksi di hari yang sama dihitung satu hari', () {
      final many = [for (var h = 0; h < 24; h++) day(10, h)];
      expect(computeStreak(many, today), 1);
      expect(computeStreak([...many, day(9, 0), day(9, 23)], today), 2);
    });

    test('transaksi bertanggal masa depan diabaikan', () {
      // Tafsiran: streak dihitung mundur dari hari ini; tanggal setelah hari
      // ini tidak memperpanjang & tidak memutus streak.
      expect(computeStreak([DateTime(2026, 3, 11)], today), 0);
      expect(computeStreak([DateTime(2026, 3, 11), day(10)], today), 1);
      expect(computeStreak([DateTime(2026, 3, 12), day(9), day(8)], today), 2);
    });

    test('lintas bulan & lintas tahun', () {
      expect(
          computeStreak([
            DateTime(2026, 12, 30),
            DateTime(2026, 12, 31),
            DateTime(2027, 1, 1),
          ], DateTime(2027, 1, 1, 7)),
          3);
      // Hari ini 1 Jan belum mencatat → dari 31 Des.
      expect(
          computeStreak([DateTime(2026, 12, 30), DateTime(2026, 12, 31)],
              DateTime(2027, 1, 1)),
          2);
    });

    test('lintas Februari kabisat 2028 dan non-kabisat 2026', () {
      expect(
          computeStreak([
            DateTime(2028, 2, 28),
            DateTime(2028, 2, 29),
            DateTime(2028, 3, 1),
          ], DateTime(2028, 3, 1)),
          3);
      // 2028: tanpa 29 Feb, 28 Feb → 1 Mar putus.
      expect(
          computeStreak([DateTime(2028, 2, 28), DateTime(2028, 3, 1)],
              DateTime(2028, 3, 1)),
          1);
      // 2026: 28 Feb → 1 Mar bersambung.
      expect(
          computeStreak([DateTime(2026, 2, 28), DateTime(2026, 3, 1)],
              DateTime(2026, 3, 1)),
          2);
    });

    test('streak panjang > 1 tahun', () {
      final start = DateTime(2025, 1, 1);
      final dates = [
        for (var i = 0; i < 400; i++)
          DateTime(start.year, start.month, start.day + i, 8)
      ];
      expect(computeStreak(dates, dates.last), 400);
    });

    test('tengah malam: 23:59:59 kemarin & 00:00 hari ini bersambung', () {
      final t = DateTime(2026, 3, 10);
      expect(computeStreak([DateTime(2026, 3, 9, 23, 59, 59), t], t), 2);
      // Jam 23:59:59 hari ini masih hari yang sama.
      expect(
          computeStreak([DateTime(2026, 3, 9, 23, 59, 59)],
              DateTime(2026, 3, 10, 23, 59, 59)),
          1);
      // Lewat tengah malam: 9 Mar jadi "kemarin lusa" → 0.
      expect(
          computeStreak(
              [DateTime(2026, 3, 9, 23, 59, 59)], DateTime(2026, 3, 11)),
          0);
    });

    test('zona waktu: tanggal & hari ini UTC dihitung per hari lokal', () {
      // Bug T-05 (diperbaiki): sebelumnya DateTime UTC dikelompokkan per hari
      // UTC, sehingga transaksi 00:30 WIB jatuh ke "kemarin".
      final t = DateTime(2026, 3, 10, 0, 30);
      final y = DateTime(2026, 3, 9, 0, 30);
      expect(computeStreak([t.toUtc(), y.toUtc()], t), 2);
      expect(computeStreak([t, y], t.toUtc()), 2);
      expect(computeStreak([t.toUtc()], t.toUtc()), 1);
    });
  });

  group('PRD §5 streak dari database & provider', () {
    late AppDatabase db;
    late TransactionRepository txs;

    setUp(() {
      db = newTestDb();
      txs = TransactionRepository(db);
    });
    tearDown(() => db.close());

    Future<int> add(DateTime date, {TxType type = TxType.expense}) =>
        type == TxType.transfer
            ? txs.transfer(
                fromWalletId: cashId, toWalletId: bcaId, amount: 1, date: date)
            : txs.add(type: type, amount: 1, walletId: cashId, date: date);

    test('semua tipe transaksi (keluar, masuk, transfer) dihitung', () async {
      // Tafsiran: PRD bilang "≥ 1 transaksi" tanpa membedakan tipe.
      await add(DateTime(2026, 3, 10, 8));
      await add(DateTime(2026, 3, 9, 8), type: TxType.income);
      await add(DateTime(2026, 3, 8, 8), type: TxType.transfer);
      expect(await txs.watchStreak(() => DateTime(2026, 3, 10, 20)).first, 3);
    });

    test(
        'banyak transaksi sehari & jam berbeda (DISTINCT per detik) tetap '
        'satu hari', () async {
      for (var m = 0; m < 10; m++) {
        await add(DateTime(2026, 3, 10, 8, m));
      }
      await add(DateTime(2026, 3, 10, 8, 0)); // tanggal persis sama
      expect(await txs.watchStreak(() => DateTime(2026, 3, 10, 9)).first, 1);
    });

    test('hapus transaksi satu-satunya hari ini: streak turun ke dari kemarin',
        () async {
      await add(DateTime(2026, 3, 9, 8));
      final id = await add(DateTime(2026, 3, 10, 8));
      final emitted = <int>[];
      final sub =
          txs.watchStreak(() => DateTime(2026, 3, 10, 9)).listen(emitted.add);
      await pumpEventQueue();
      await txs.delete(id);
      await pumpEventQueue();
      await sub.cancel();
      expect(emitted.first, 2);
      expect(emitted.last, 1);
    });

    test('hapus transaksi di tengah streak memutusnya', () async {
      await add(DateTime(2026, 3, 8, 8));
      final mid = await add(DateTime(2026, 3, 9, 8));
      await add(DateTime(2026, 3, 10, 8));
      final now = DateTime(2026, 3, 10, 9);
      expect(await txs.watchStreak(() => now).first, 3);
      await txs.delete(mid);
      expect(await txs.watchStreak(() => now).first, 1);
    });

    test('transaksi masa depan di DB tidak menambah streak', () async {
      await add(DateTime(2026, 3, 11, 8));
      await add(DateTime(2026, 3, 12, 8));
      expect(await txs.watchStreak(() => DateTime(2026, 3, 10, 9)).first, 0);
    });

    test('streakProvider memakai clockProvider (deterministik)', () async {
      await add(DateTime(2026, 12, 31, 23, 59, 59));
      await add(DateTime(2027, 1, 1, 0, 0));
      for (final c in [
        (DateTime(2027, 1, 1, 0, 0), 2),
        (DateTime(2027, 1, 2, 23, 59), 2), // hari ini kosong, kemarin ada
        (DateTime(2027, 1, 3), 0),
      ]) {
        final container = ProviderContainer(overrides: [
          dbProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => c.$1),
        ]);
        expect(await container.read(streakProvider.future), c.$2,
            reason: 'clock ${c.$1}');
        container.dispose();
      }
    });
  });
}
