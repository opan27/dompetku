import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository cats;
  late BudgetRepository budgets;
  late TransactionRepository txs;

  setUp(() {
    db = newTestDb();
    cats = CategoryRepository(db);
    budgets = BudgetRepository(db);
    txs = TransactionRepository(db);
  });
  tearDown(() => db.close());

  group('CategoryRepository', () {
    test('daftar per tipe dari seed', () async {
      final expense = await cats.watchCategories(type: TxType.expense).first;
      final income = await cats.getCategories(type: TxType.income);
      expect(expense, hasLength(8));
      expect(income.map((c) => c.name), ['Gaji', 'Lainnya']);
    });

    test('tambah, edit, hapus kategori yang belum dipakai', () async {
      final id = await cats.add(
          name: 'Hiburan', type: TxType.expense, icon: 'game', color: '#FFF');
      final c = (await cats.getById(id))!;
      await cats.update(c.copyWith(name: 'Game'));
      expect((await cats.getById(id))!.name, 'Game');

      await budgets.setLimit(categoryId: id, month: '2026-03', limitAmount: 1);
      await cats.delete(id); // budget kategori ikut terhapus
      expect(await cats.getById(id), isNull);
      expect(await budgets.watchBudgets('2026-03').first, isEmpty);
    });

    test('kategori yang dipakai transaksi tidak bisa dihapus', () async {
      await txs.add(
          type: TxType.expense,
          amount: 1,
          walletId: cashId,
          categoryId: makanId);
      expect(
          () => cats.delete(makanId), throwsA(isA<CategoryInUseException>()));
    });

    test('tipe transfer dan nama kosong ditolak', () async {
      expect(
          () => cats.add(
              name: 'X', type: TxType.transfer, icon: 'x', color: '#000'),
          throwsA(isA<InvalidInputException>()));
      expect(
          () => cats.add(
              name: ' ', type: TxType.expense, icon: 'x', color: '#000'),
          throwsA(isA<InvalidInputException>()));
    });
  });

  group('BudgetRepository', () {
    final today = DateTime(2026, 3, 22);

    Future<void> spend(int cat, int amount, DateTime date) => txs.add(
        type: TxType.expense,
        amount: amount,
        walletId: cashId,
        categoryId: cat,
        date: date);

    test('total terpakai per kategori per bulan + status + sisa per hari',
        () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 1000000);
      await budgets.setLimit(
          categoryId: transportId, month: '2026-03', limitAmount: 200000);
      await spend(makanId, 300000, DateTime(2026, 3, 2));
      await spend(makanId, 100000, DateTime(2026, 3, 20));
      await spend(makanId, 999999, DateTime(2026, 2, 28)); // bulan lain
      await spend(transportId, 250000, DateTime(2026, 3, 5));
      // Pemasukan & transfer tidak dihitung. Repository kini menolak
      // pemasukan berkategori pengeluaran, jadi data lama ini disisipkan
      // langsung ke DB untuk memastikan query budget tetap kebal.
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
          type: TxType.income,
          amount: 5,
          walletId: cashId,
          categoryId: const Value(makanId),
          date: DateTime(2026, 3, 3)));

      final list =
          await budgets.watchBudgets('2026-03', today: () => today).first;
      expect(list, hasLength(2));
      // Terburuk dulu.
      final transport = list.first;
      expect(transport.category.id, transportId);
      expect(transport.spent, 250000);
      expect(transport.status, BudgetStatus.jebol);
      expect(transport.dailyAllowance, 0);

      final makan = list.last;
      expect(makan.spent, 400000);
      expect(makan.remaining, 600000);
      expect(makan.percent, 40);
      expect(makan.status, BudgetStatus.aman);
      // Sisa hari 22–31 Maret = 10 hari.
      expect(makan.dailyAllowance, 60000);
    });

    test('setLimit menimpa limit kategori+bulan yang sama', () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 100);
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 200);
      final list = await budgets.watchBudgets('2026-03').first;
      expect(list.single.limit, 200);
      expect(
          () => budgets.setLimit(
              categoryId: makanId, month: '2026-03', limitAmount: 0),
          throwsA(isA<InvalidInputException>()));
    });

    test('budget terburuk: null jika semua aman', () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 100000);
      await spend(makanId, 10000, DateTime(2026, 3, 1));
      expect(
          await budgets.watchWorstBudget('2026-03', today: () => today).first,
          isNull);
      await spend(makanId, 75000, DateTime(2026, 3, 2));
      final worst =
          await budgets.watchWorstBudget('2026-03', today: () => today).first;
      expect(worst!.status, BudgetStatus.hatiHati);
    });

    test('salin dari bulan lalu tanpa menimpa yang sudah ada', () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-02', limitAmount: 100);
      await budgets.setLimit(
          categoryId: transportId, month: '2026-02', limitAmount: 50);
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 999);

      expect(await budgets.copyFromPreviousMonth('2026-03'), 1);
      final list = await budgets.watchBudgets('2026-03').first;
      final byCat = {for (final b in list) b.category.id: b.limit};
      expect(byCat, {makanId: 999, transportId: 50});

      // Januari → salin dari Desember tahun lalu.
      await budgets.setLimit(
          categoryId: makanId, month: '2025-12', limitAmount: 7);
      expect(await budgets.copyFromPreviousMonth('2026-01'), 1);
    });

    test('hapus budget', () async {
      await budgets.setLimit(
          categoryId: makanId, month: '2026-03', limitAmount: 100);
      final b = (await budgets.watchBudgets('2026-03').first).single;
      await budgets.delete(b.budget.id);
      expect(await budgets.watchBudgets('2026-03').first, isEmpty);
    });
  });
}
