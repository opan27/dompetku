// T-05 — Aturan budget PRD §5 ("Status budget", "Sisa per hari") dan
// PRD §6.3 (kartu peringatan budget) / §6.9 (chip AMAN / % / JEBOL).
// Melengkapi test/unit/business_rules_test.dart & category_budget_repository_test.dart:
// fokus ke kasus batas.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repositories/test_db.dart';

void main() {
  // ─── PRD §5: Status budget ─────────────────────────────────────────────
  group('PRD §5 status budget — ambang persis', () {
    BudgetStatus st(int spent, int limit) =>
        budgetStatusOf(spent: spent, limit: limit);

    test('80% persis = hati-hati, 1 rupiah di bawahnya = aman', () {
      expect(st(799999, 1000000), BudgetStatus.aman);
      expect(st(800000, 1000000), BudgetStatus.hatiHati);
    });

    test('limit yang tidak habis dibagi: 80% dari 333.333 = 266.666,4', () {
      // Aritmetika int: 266.666 < 80% → aman; 266.667 ≥ 80% → hati-hati.
      expect(st(266666, 333333), BudgetStatus.aman);
      expect(st(266667, 333333), BudgetStatus.hatiHati);
      // Limit kecil: 80% dari 3 = 2,4.
      expect(st(2, 3), BudgetStatus.aman);
      expect(st(3, 3), BudgetStatus.hatiHati);
    });

    test('100% persis masih hati-hati, lewat 1 rupiah = jebol', () {
      expect(st(1000000, 1000000), BudgetStatus.hatiHati);
      expect(st(1000001, 1000000), BudgetStatus.jebol);
    });

    test('jauh lewat 100% tetap jebol, persen bisa > 100', () {
      expect(st(3500000, 1000000), BudgetStatus.jebol);
      expect(budgetPercent(spent: 3500000, limit: 1000000), 350);
    });

    test('belum terpakai = aman, 0%', () {
      expect(st(0, 500000), BudgetStatus.aman);
      expect(budgetPercent(spent: 0, limit: 500000), 0);
    });

    test('persen dibulatkan ke bawah & konsisten dengan status', () {
      // 79,99% → 79 & aman; 80% → 80 & hati-hati.
      expect(budgetPercent(spent: 7999, limit: 10000), 79);
      expect(budgetPercent(spent: 8000, limit: 10000), 80);
      // Ambigu PRD: 100,5% dibulatkan ke bawah tampil 100, tapi statusnya
      // sudah jebol (> 100%). UI sebaiknya memakai status (chip JEBOL),
      // bukan angka persen, untuk menentukan jebol.
      expect(budgetPercent(spent: 1005, limit: 1000), 100);
      expect(st(1005, 1000), BudgetStatus.jebol);
    });

    test('limit 0: belum terpakai aman, terpakai sedikit pun jebol', () {
      // Tafsiran: limit 0 berarti "tidak boleh belanja" → pakai > 0 = jebol.
      // Repository menolak limit ≤ 0, jadi ini hanya jaring pengaman.
      expect(st(0, 0), BudgetStatus.aman);
      expect(st(1, 0), BudgetStatus.jebol);
      expect(budgetPercent(spent: 0, limit: 0), 0);
      expect(budgetPercent(spent: 1, limit: 0), 100);
    });

    test('nominal besar (11 digit) tidak overflow', () {
      expect(st(79999999999, 99999999999), BudgetStatus.aman);
      expect(st(80000000000, 100000000000), BudgetStatus.hatiHati);
      expect(budgetPercent(spent: 99999999999, limit: 1), 9999999999900);
    });
  });

  // ─── PRD §5: Sisa per hari ─────────────────────────────────────────────
  group('PRD §5 sisa per hari', () {
    // Tafsiran: "sisa hari di bulan berjalan" termasuk hari ini (hari ini
    // masih boleh belanja). Di hari terakhir bulan sisa hari = 1.
    test('jumlah hari: Feb kabisat 2024/2028 = 29, Feb 2026 = 28', () {
      expect(daysInMonth(DateTime(2024, 2)), 29);
      expect(daysInMonth(DateTime(2028, 2)), 29);
      expect(daysInMonth(DateTime(2026, 2)), 28);
      expect(daysInMonth(DateTime(2100, 2)), 28); // bukan kabisat (abad)
      expect(daysInMonth(DateTime(2000, 2)), 29);
      expect(daysInMonth(DateTime(2026, 12)), 31);
    });

    test('sisa hari termasuk hari ini, di hari terakhir = 1', () {
      expect(remainingDaysInMonth(DateTime(2024, 2), DateTime(2024, 2, 1)), 29);
      expect(remainingDaysInMonth(DateTime(2024, 2), DateTime(2024, 2, 28)), 2);
      expect(remainingDaysInMonth(DateTime(2028, 2), DateTime(2028, 2, 29)), 1);
      expect(
          remainingDaysInMonth(DateTime(2026, 12), DateTime(2026, 12, 31)), 1);
    });

    test('hari terakhir Feb kabisat: seluruh sisa limit jadi jatah hari ini',
        () {
      expect(
          dailyAllowance(
              limit: 1000000,
              spent: 400000,
              month: DateTime(2028, 2),
              today: DateTime(2028, 2, 29, 23, 59)),
          600000);
      // 28 Feb 2024 → masih 2 hari (28 & 29).
      expect(
          dailyAllowance(
              limit: 1000000,
              spent: 400000,
              month: DateTime(2024, 2),
              today: DateTime(2024, 2, 28)),
          300000);
    });

    test('dibulatkan ke bawah', () {
      // 1000 ÷ 3 hari = 333,33 → 333.
      expect(
          dailyAllowance(
              limit: 1000,
              spent: 0,
              month: DateTime(2026, 3),
              today: DateTime(2026, 3, 29)),
          333);
      // Sisa lebih kecil dari jumlah hari → 0, bukan pecahan.
      expect(
          dailyAllowance(
              limit: 10,
              spent: 0,
              month: DateTime(2026, 3),
              today: DateTime(2026, 3, 1)),
          0);
    });

    test('minimum 0: habis persis atau jebol', () {
      final m = DateTime(2026, 3);
      final t = DateTime(2026, 3, 15);
      expect(dailyAllowance(limit: 500, spent: 500, month: m, today: t), 0);
      expect(dailyAllowance(limit: 500, spent: 501, month: m, today: t), 0);
      expect(dailyAllowance(limit: 0, spent: 0, month: m, today: t), 0);
    });

    test('budget bulan depan dibagi seluruh hari bulan itu', () {
      expect(
          dailyAllowance(
              limit: 2900000,
              spent: 0,
              month: DateTime(2028, 2),
              today: DateTime(2028, 1, 31)),
          100000);
    });

    test('pergantian tahun: 31 Des sisa 1 hari, 1 Jan bulan Des sudah lewat',
        () {
      final des = DateTime(2026, 12);
      expect(
          dailyAllowance(
              limit: 700, spent: 0, month: des, today: DateTime(2026, 12, 31)),
          700);
      expect(
          dailyAllowance(
              limit: 700, spent: 0, month: des, today: DateTime(2027, 1, 1)),
          0);
    });

    test('tengah malam: 23:59:59 masih hari ini, 00:00 sudah hari baru', () {
      final m = DateTime(2026, 3);
      expect(remainingDaysInMonth(m, DateTime(2026, 3, 30, 23, 59, 59)), 2);
      expect(remainingDaysInMonth(m, DateTime(2026, 3, 31)), 1);
      expect(remainingDaysInMonth(m, DateTime(2026, 4, 1)), 0);
    });

    test('zona waktu: "hari ini" berupa DateTime UTC dihitung per hari lokal',
        () {
      // Bug T-05 (diperbaiki): sebelumnya hari & bulan dibaca dari field
      // UTC sehingga di WIB (UTC+7) jam 00:00–06:59 dianggap hari kemarin.
      final local = DateTime(2026, 4, 1, 0, 30);
      expect(remainingDaysInMonth(DateTime(2026, 4), local.toUtc()),
          remainingDaysInMonth(DateTime(2026, 4), local));
      expect(monthKey(local.toUtc()), '2026-04');
      expect(monthRange(local.toUtc()).start, DateTime(2026, 4));
    });
  });

  // ─── Repository + provider ─────────────────────────────────────────────
  group('PRD §5/§6.3/§6.9 budget di repository', () {
    late AppDatabase db;
    late BudgetRepository budgets;
    late TransactionRepository txs;

    setUp(() {
      db = newTestDb();
      budgets = BudgetRepository(db);
      txs = TransactionRepository(db);
    });
    tearDown(() => db.close());

    Future<int> spend(int cat, int amount, DateTime date) => txs.add(
        type: TxType.expense,
        amount: amount,
        walletId: cashId,
        categoryId: cat,
        date: date);

    Future<BudgetUsage> usage(String month, DateTime today, int cat) async =>
        (await budgets.watchBudgets(month, today: () => today).first)
            .firstWhere((u) => u.category.id == cat);

    test('budget tanpa transaksi: terpakai 0, aman, jatah = limit ÷ hari',
        () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2024-02', limitAmount: 2900000);
      final u = await usage('2024-02', DateTime(2024, 2, 1), makanId);
      expect(u.spent, 0);
      expect(u.status, BudgetStatus.aman);
      expect(u.dailyAllowance, 100000);
      expect(u.progress, 0);
    });

    test('limit ≤ 0 ditolak (tidak ada budget 0 di DB)', () async {
      for (final limit in [0, -1]) {
        expect(
            () => budgets.setLimit(
                categoryId: makanId, month: '2026-03', limitAmount: limit),
            throwsA(isA<InvalidInputException>()));
      }
      expect(await budgets.watchBudgets('2026-03').first, isEmpty);
    });

    test('ambang 80% & 100% lewat transaksi sungguhan', () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 100000);
      final today = DateTime(2026, 3, 10);
      await spend(makanId, 79999, DateTime(2026, 3, 1));
      expect(
          (await usage('2026-03', today, makanId)).status, BudgetStatus.aman);
      await spend(makanId, 1, DateTime(2026, 3, 2));
      expect((await usage('2026-03', today, makanId)).status,
          BudgetStatus.hatiHati);
      await spend(makanId, 20000, DateTime(2026, 3, 3));
      var u = await usage('2026-03', today, makanId);
      expect(u.status, BudgetStatus.hatiHati);
      expect(u.percent, 100);
      expect(u.dailyAllowance, 0);
      await spend(makanId, 1, DateTime(2026, 3, 4));
      u = await usage('2026-03', today, makanId);
      expect(u.status, BudgetStatus.jebol);
      expect(u.remaining, -1);
      expect(u.progress, 1); // bar dipotong di 100%
    });

    test('tengah malam: 23:59:59 akhir bulan masuk bulan itu, 00:00 bulan baru',
        () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 1000);
      await budgets.setLimit(
          categoryId: makanId, month: '2026-04', limitAmount: 1000);
      await spend(makanId, 100, DateTime(2026, 3, 1)); // awal bulan inklusif
      await spend(makanId, 200, DateTime(2026, 3, 31, 23, 59, 59));
      await spend(makanId, 400, DateTime(2026, 4, 1));
      final today = DateTime(2026, 4, 1);
      expect((await usage('2026-03', today, makanId)).spent, 300);
      expect((await usage('2026-04', today, makanId)).spent, 400);
    });

    test(
        'transfer & pemasukan tidak memakai budget; edit expense → transfer '
        'mengeluarkan dari budget', () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 100000);
      final id = await spend(makanId, 90000, DateTime(2026, 3, 5));
      final today = DateTime(2026, 3, 10);
      expect((await usage('2026-03', today, makanId)).status,
          BudgetStatus.hatiHati);

      final tx = (await txs.getById(id))!;
      await txs.update(
          tx.copyWith(type: TxType.transfer, toWalletId: const Value(bcaId)));
      final u = await usage('2026-03', today, makanId);
      expect(u.spent, 0);
      expect(u.status, BudgetStatus.aman);
    });

    test(
        'kartu peringatan: antar hati-hati pilih persen terbesar; jebol '
        'selalu menang', () async {
      final today = DateTime(2026, 3, 10);
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 1000);
      await budgets.setLimit(
          categoryId: transportId, month: '2026-03', limitAmount: 1000);
      await spend(makanId, 850, DateTime(2026, 3, 1));
      await spend(transportId, 950, DateTime(2026, 3, 1));
      var worst =
          await budgets.watchWorstBudget('2026-03', today: () => today).first;
      expect(worst!.category.id, transportId);

      // Kategori ketiga jebol tipis (100,1%) → jadi yang terburuk.
      const kosId = 3;
      await budgets.setLimit(
          categoryId: kosId, month: '2026-03', limitAmount: 1000);
      await spend(kosId, 1001, DateTime(2026, 3, 2));
      worst =
          await budgets.watchWorstBudget('2026-03', today: () => today).first;
      expect(worst!.category.id, kosId);
      expect(worst.status, BudgetStatus.jebol);
    });

    test('kartu peringatan ikut berubah realtime saat transaksi dihapus',
        () async {
      final today = DateTime(2026, 3, 10);
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 1000);
      final id = await spend(makanId, 800, DateTime(2026, 3, 1));
      final emitted = <BudgetStatus?>[];
      final sub = budgets
          .watchWorstBudget('2026-03', today: () => today)
          .listen((u) => emitted.add(u?.status));
      await pumpEventQueue();
      await txs.delete(id);
      await pumpEventQueue();
      await sub.cancel();
      expect(emitted.first, BudgetStatus.hatiHati);
      expect(emitted.last, isNull); // semua aman → kartu disembunyikan
    });

    test('provider bulan berjalan mengikuti clock: 29 Feb 2028 23:59',
        () async {
      final container = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2028, 2, 29, 23, 59)),
      ]);
      addTearDown(container.dispose);
      await budgets.setLimit(
          categoryId: makanId, month: '2028-02', limitAmount: 500000);
      await spend(makanId, 100000, DateTime(2028, 2, 29, 12));
      await spend(makanId, 999, DateTime(2028, 3, 1)); // bulan depan

      final list = await container.read(currentBudgetsProvider.future);
      expect(list.single.budget.month, '2028-02');
      expect(list.single.spent, 100000);
      expect(list.single.dailyAllowance, 400000); // sisa 1 hari
      expect(await container.read(worstBudgetProvider.future), isNull);
    });
  });
}
