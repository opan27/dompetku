// T-20 — Query & provider Statistik (PRD §5 "Transfer tidak dihitung
// pengeluaran di statistik", PRD §6.6).
// Kalender: 1 Maret 2026 = Minggu, jadi Maret punya 5 Minggu/Senin/Selasa
// dan 4 Sabtu.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/data/stats_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

const kosId = 3;
const kuotaId = 4;

void main() {
  late AppDatabase db;
  late StatsRepository repo;
  late TransactionRepository tx;

  setUp(() {
    db = newTestDb();
    repo = StatsRepository(db);
    tx = TransactionRepository(db);
  });
  tearDown(() => db.close());

  Future<void> spend(int amount, DateTime date, {int? cat = makanId}) =>
      tx.add(type: TxType.expense, amount: amount, walletId: cashId, categoryId: cat, date: date);

  final apr10 = DateTime(2026, 4, 10);

  group('total keluar per bulan (6 batang)', () {
    test('urut lama → baru, bulan kosong = 0, lintas tahun', () async {
      await spend(100000, DateTime(2025, 11, 5));
      await spend(50000, DateTime(2026, 1, 20));
      await spend(25000, DateTime(2026, 1, 21));
      await spend(70000, DateTime(2026, 3, 1));
      // Di luar jendela 6 bulan.
      await spend(999000, DateTime(2025, 9, 30));
      await spend(999000, DateTime(2026, 4, 1));

      final bars = await repo.getMonthlyExpense(DateTime(2026, 3));
      expect(bars, [
        MonthTotal(DateTime(2025, 10), 0),
        MonthTotal(DateTime(2025, 11), 100000),
        MonthTotal(DateTime(2025, 12), 0),
        MonthTotal(DateTime(2026, 1), 75000),
        MonthTotal(DateTime(2026, 2), 0),
        MonthTotal(DateTime(2026, 3), 70000),
      ]);
    });

    test('transfer & pemasukan tidak dihitung pengeluaran', () async {
      await spend(10000, DateTime(2026, 3, 2));
      await tx.transfer(fromWalletId: cashId, toWalletId: bcaId, amount: 500000, date: DateTime(2026, 3, 3));
      await tx.add(
          type: TxType.income, amount: 3000000, walletId: cashId, categoryId: gajiId, date: DateTime(2026, 3, 4));

      final s = await repo.getStats(DateTime(2026, 3), today: apr10);
      expect(s.expense, 10000);
      expect(s.bars.last.expense, 10000);
      expect(s.categories.map((c) => c.category?.id), [makanId]);
      expect(s.insight.spendiestDay!.total, 10000);
    });

    test('batas bulan pakai waktu lokal (23.59.59 vs 00.00)', () async {
      await spend(1000, DateTime(2026, 2, 28, 23, 59, 59));
      await spend(2000, DateTime(2026, 3, 1));
      await spend(4000, DateTime(2026, 3, 31, 23, 59, 59));
      await spend(8000, DateTime(2026, 4, 1));

      final bars = await repo.getMonthlyExpense(DateTime(2026, 4));
      expect(bars.map((b) => b.expense).toList(), [0, 0, 0, 1000, 6000, 8000]);

      // Argumen UTC / tengah bulan dinormalisasi ke awal bulan lokal.
      final s = await repo.getStats(DateTime(2026, 3, 15, 13), today: apr10);
      expect(s.month, DateTime(2026, 3));
      expect(s.expense, 6000);
      final utc = await repo.getStats(DateTime(2026, 3, 15).toUtc(), today: apr10);
      expect(utc.month, DateTime(2026, 3));
      expect(utc.expense, 6000);
    });

    test('per tanggal: batas hari lokal', () async {
      await spend(1000, DateTime(2026, 3, 1, 23, 59, 59));
      await spend(2000, DateTime(2026, 3, 2));
      await spend(3000, DateTime(2026, 3, 31, 12));
      expect(await repo.getDailyExpense(DateTime(2026, 3)), {1: 1000, 2: 2000, 31: 3000});
    });
  });

  group('kategori bulan terpilih', () {
    test('urut terbesar + persen dari total + lebar bar relatif teratas', () async {
      await spend(600000, DateTime(2026, 3, 2));
      await spend(300000, DateTime(2026, 3, 3), cat: kosId);
      await spend(100000, DateTime(2026, 3, 4), cat: transportId);
      // Bulan lain tidak ikut.
      await spend(777000, DateTime(2026, 2, 4), cat: kuotaId);

      final s = await repo.getStats(DateTime(2026, 3), today: apr10);
      expect(s.categories.map((c) => c.category!.name), ['Makan', 'Kos', 'Transport']);
      expect(s.categories.map((c) => c.total), [600000, 300000, 100000]);
      expect(s.categories.map((c) => c.percent), [60, 30, 10]);
      expect(s.categories.map((c) => c.barPercent), [100, 50, 17]);
      expect(s.categories.first.category!.icon, 'food');
      expect(s.categories.first.category!.color, '#FFDCC7');
    });

    test('pengeluaran tanpa kategori tetap dihitung (category null)', () async {
      await spend(30000, DateTime(2026, 3, 2), cat: null);
      await spend(70000, DateTime(2026, 3, 2));
      final s = await repo.getStats(DateTime(2026, 3), today: apr10);
      expect(s.expense, 100000);
      expect(s.categories.map((c) => c.category?.id), [makanId, null]);
      expect(s.categories.last.percent, 30);
      // Insight kategori naik hanya untuk kategori bernama.
      expect(s.insight.sharpestRise!.category.id, makanId);
    });
  });

  group('delta % vs bulan lalu', () {
    test('naik & turun, dibulatkan', () async {
      await spend(200000, DateTime(2026, 2, 10));
      await spend(225000, DateTime(2026, 3, 10));
      await spend(150000, DateTime(2026, 4, 10));
      final mar = await repo.getStats(DateTime(2026, 3), today: apr10);
      expect(mar.previousExpense, 200000);
      expect(mar.deltaPercent, 13); // 12,5% → 13
      final apr = await repo.getStats(DateTime(2026, 4), today: apr10);
      expect(apr.deltaPercent, -33); // −33,3%
    });

    test('bulan lalu 0 → null (tidak bisa dibandingkan)', () async {
      await spend(50000, DateTime(2026, 3, 10));
      final s = await repo.getStats(DateTime(2026, 3), today: apr10);
      expect(s.previousExpense, 0);
      expect(s.deltaPercent, isNull);
      // Bulan ini 0, bulan lalu ada → −100%.
      final apr = await repo.getStats(DateTime(2026, 4), today: apr10);
      expect(apr.expense, 0);
      expect(apr.deltaPercent, -100);
    });
  });

  group('insight hari paling boros', () {
    test('pakai rata-rata per hari, bukan total (5 Minggu vs 4 Sabtu)', () async {
      // Sabtu: 200rb / 4 Sabtu = 50rb. Minggu: 240rb / 5 Minggu = 48rb.
      await spend(100000, DateTime(2026, 3, 7, 19));
      await spend(100000, DateTime(2026, 3, 14));
      await spend(240000, DateTime(2026, 3, 1));
      final d = (await repo.getStats(DateTime(2026, 3), today: apr10)).insight.spendiestDay!;
      expect(d.weekday, DateTime.saturday);
      expect(d.total, 200000);
      expect(d.occurrences, 4);
      expect(d.average, 50000);
    });

    test('bulan berjalan: hanya hari s.d. hari ini yang dihitung', () async {
      // Hari ini 10 Mar: Minggu (1, 8) = 2 kali, Sabtu (7) = 1 kali.
      await spend(60000, DateTime(2026, 3, 1));
      await spend(40000, DateTime(2026, 3, 7));
      final d = (await repo.getStats(DateTime(2026, 3), today: DateTime(2026, 3, 10))).insight.spendiestDay!;
      expect(d.weekday, DateTime.saturday);
      expect(d.occurrences, 1);
      expect(d.average, 40000);
    });

    test('tidak ada pengeluaran → null', () async {
      final s = await repo.getStats(DateTime(2026, 3), today: apr10);
      expect(s.insight.spendiestDay, isNull);
      expect(s.insight.sharpestRise, isNull);
      expect(s.insight.isEmpty, isTrue);
      expect(s.categories, isEmpty);
      expect(s.bars, hasLength(6));
      expect(s.maxBar, 0);
    });
  });

  group('insight kategori naik paling tajam', () {
    test('kenaikan nominal terbesar menang, bukan persen', () async {
      await spend(100000, DateTime(2026, 2, 3));
      await spend(300000, DateTime(2026, 3, 3)); // Makan +200rb (+200%)
      await spend(10000, DateTime(2026, 2, 3), cat: transportId);
      await spend(50000, DateTime(2026, 3, 3), cat: transportId); // +400%
      await spend(90000, DateTime(2026, 2, 3), cat: kosId);
      await spend(10000, DateTime(2026, 3, 3), cat: kosId); // turun
      final r = (await repo.getStats(DateTime(2026, 3), today: apr10)).insight.sharpestRise!;
      expect(r.category.name, 'Makan');
      expect(r.previous, 100000);
      expect(r.current, 300000);
      expect(r.increase, 200000);
      expect(r.percent, 200);
    });

    test('kategori baru (bulan lalu 0) ikut, persen null', () async {
      await spend(100000, DateTime(2026, 2, 3));
      await spend(150000, DateTime(2026, 3, 3)); // +50rb
      await spend(250000, DateTime(2026, 3, 4), cat: kuotaId); // baru
      final r = (await repo.getStats(DateTime(2026, 3), today: apr10)).insight.sharpestRise!;
      expect(r.category.id, kuotaId);
      expect(r.increase, 250000);
      expect(r.percent, isNull);
    });

    test('semua turun → null', () async {
      await spend(100000, DateTime(2026, 2, 3));
      await spend(50000, DateTime(2026, 3, 3));
      final s = await repo.getStats(DateTime(2026, 3), today: apr10);
      expect(s.insight.sharpestRise, isNull);
      expect(s.insight.spendiestDay, isNotNull);
    });
  });

  group('rentang bulan (pemilih tahun/bulan)', () {
    test('kosong lalu ikut transaksi paling awal/akhir', () async {
      expect(await repo.watchRange().first, const StatsRange());
      await spend(1000, DateTime(2025, 11, 30, 23, 59));
      await tx.transfer(fromWalletId: cashId, toWalletId: bcaId, amount: 1000, date: DateTime(2026, 2, 1));
      final r = await repo.watchRange().first;
      expect(r.first, DateTime(2025, 11));
      expect(r.last, DateTime(2026, 2));
      expect(r.years, [2025, 2026]);
      expect(r.monthsOf(2025), [DateTime(2025, 11), DateTime(2025, 12)]);
      expect(r.monthsOf(2026), [DateTime(2026, 1), DateTime(2026, 2)]);
      expect(r.including(DateTime(2026, 4, 9)).last, DateTime(2026, 4));
    });
  });

  group('provider (realtime)', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 3, 10, 9)),
      ]);
    });
    tearDown(() => container.dispose());

    test('statsProvider ikut berubah setelah transaksi & kategori diubah', () async {
      final march = DateTime(2026, 3);
      final sub = container.listen(statsProvider(march), (_, __) {});
      final first = await container.read(statsProvider(march).future);
      expect(first.expense, 0);
      expect(first.deltaPercent, isNull);

      await container.read(transactionRepositoryProvider).add(
          type: TxType.expense, amount: 45000, walletId: cashId, categoryId: makanId, date: DateTime(2026, 3, 9, 12));
      await pumpEventQueue();
      final s = container.read(statsProvider(march)).value!;
      expect(s.expense, 45000);
      expect(s.bars.last.expense, 45000);
      expect(s.categories.single.category!.name, 'Makan');
      expect(s.insight.spendiestDay!.weekday, DateTime.monday);

      // Ganti nama kategori juga memicu update.
      final cat = await container.read(categoryRepositoryProvider).watchById(makanId).first;
      await container.read(categoryRepositoryProvider).update(cat!.copyWith(name: 'Jajan'));
      await pumpEventQueue();
      expect(container.read(statsProvider(march)).value!.categories.single.category!.name, 'Jajan');
      sub.close();
    });

    test('provider family per bulan autoDispose: stream ditutup saat tak ditonton lagi', () async {
      final bulan = [for (var m = 1; m <= 3; m++) DateTime(2026, m)];
      final subs = [
        for (final m in bulan) ...[
          container.listen(statsProvider(m), (_, __) {}),
          container.listen(monthlyExpenseProvider(m), (_, __) {}),
        ],
      ];
      await container.read(statsProvider(bulan.last).future);
      for (final m in bulan) {
        expect(container.exists(statsProvider(m)), isTrue);
      }
      for (final s in subs) {
        s.close();
      }
      await pumpEventQueue();
      for (final m in bulan) {
        expect(container.exists(statsProvider(m)), isFalse);
        expect(container.exists(monthlyExpenseProvider(m)), isFalse);
      }
    });

    test('currentStatsProvider, monthlyExpenseProvider, statsRangeProvider', () async {
      final subs = [
        container.listen(currentStatsProvider, (_, __) {}),
        container.listen(monthlyExpenseProvider(DateTime(2026, 3)), (_, __) {}),
        container.listen(statsRangeProvider, (_, __) {}),
      ];
      expect((await container.read(currentStatsProvider.future)).month, DateTime(2026, 3));
      final range = await container.read(statsRangeProvider.future);
      // Belum ada transaksi → tetap memuat bulan berjalan.
      expect(range.first, DateTime(2026, 3));
      expect(range.last, DateTime(2026, 3));

      await container
          .read(transactionRepositoryProvider)
          .add(type: TxType.expense, amount: 20000, walletId: cashId, categoryId: makanId, date: DateTime(2026, 1, 2));
      await pumpEventQueue();
      expect(container.read(monthlyExpenseProvider(DateTime(2026, 3))).value!.map((b) => b.expense),
          [0, 0, 0, 20000, 0, 0]);
      expect(container.read(statsRangeProvider).value!.first, DateTime(2026, 1));
      expect(container.read(currentStatsProvider).value!.expense, 0);
      for (final s in subs) {
        s.close();
      }
    });
  });
}
