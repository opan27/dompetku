// Perbaikan temuan QA M0: urutan kategori, escape pencarian,
// TxFilter.copyWith yang bisa mengosongkan filter, streak berjendela.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository cats;
  late TransactionRepository txs;

  setUp(() {
    db = newTestDb();
    cats = CategoryRepository(db);
    txs = TransactionRepository(db);
  });
  tearDown(() => db.close());

  group('CategoryRepository: urutan', () {
    Future<List<int>> ids({TxType? type}) async =>
        (await cats.getCategories(type: type)).map((c) => c.id).toList();

    test('urut sortOrder lalu id; kategori baru di akhir', () async {
      // Seed: 1–6 pengeluaran, 7–8 pemasukan, 9–10 pengeluaran bawaan v6.
      expect(await ids(), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      final a = await cats.add(
          name: 'Hiburan', type: TxType.expense, icon: 'game', color: '#FFF');
      final b = await cats.add(
          name: 'Bonus', type: TxType.income, icon: 'gift', color: '#FFF');
      expect((await cats.getById(a))!.sortOrder, 11);
      expect((await cats.getById(b))!.sortOrder, 12);
      expect(await ids(), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, a, b]);
      expect(await ids(type: TxType.expense), [1, 2, 3, 4, 5, 6, 9, 10, a]);
    });

    test('sortOrder sama → seri diurutkan id', () async {
      await db.customStatement('UPDATE categories SET sort_order = 0');
      expect(await ids(), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    });

    test('reorder menyimpan urutan baru & stream ikut berubah', () async {
      final emitted = <List<int>>[];
      final sub = cats
          .watchCategories(type: TxType.expense)
          .listen((l) => emitted.add(l.map((c) => c.id).toList()));
      await pumpEventQueue();

      await cats.reorder([10, 9, 6, 5, 4, 3, 2, 1]);
      await pumpEventQueue();
      expect(emitted.last, [10, 9, 6, 5, 4, 3, 2, 1]);
      // Kategori pemasukan tidak tersentuh.
      expect(await ids(type: TxType.income), [7, 8]);
      expect((await cats.getById(7))!.sortOrder, 7);
      await sub.cancel();

      // Kategori baru tetap di akhir setelah reorder.
      final id = await cats.add(
          name: 'Hiburan', type: TxType.expense, icon: 'game', color: '#FFF');
      expect(await ids(type: TxType.expense), [10, 9, 6, 5, 4, 3, 2, 1, id]);
    });

    test('reorder atomik: id tak dikenal / dobel ditolak tanpa perubahan',
        () async {
      await expectLater(
          cats.reorder([2, 1, 999]), throwsA(isA<InvalidInputException>()));
      expect(await ids(type: TxType.expense), [1, 2, 3, 4, 5, 6, 9, 10]);
      await expectLater(
          cats.reorder([1, 1]), throwsA(isA<InvalidInputException>()));
      expect(await ids(type: TxType.expense), [1, 2, 3, 4, 5, 6, 9, 10]);
    });

    test('update kategori mempertahankan sortOrder', () async {
      await cats.reorder([3, 1, 2]);
      final c = (await cats.getById(1))!;
      await cats.update(c.copyWith(name: 'Jajan'));
      expect((await cats.getById(1))!.sortOrder, 2);
    });
  });

  group('Pencarian: karakter khusus LIKE di-escape', () {
    Future<List<String>> search(String q) async =>
        (await txs.getTransactions(TxFilter(query: q)))
            .map((v) => v.tx.note)
            .toList();

    setUp(() async {
      var day = 1;
      for (final note in [
        'diskon 50% kopi',
        'Dana_2 topup',
        'Dana 2 topup',
        r'path C:\temp',
        'biasa',
      ]) {
        await txs.add(
            type: TxType.expense,
            amount: 1000,
            walletId: cashId,
            note: note,
            date: DateTime(2026, 3, day++));
      }
    });

    test('escapeLike', () {
      expect(TransactionRepository.escapeLike(r'a%b_c\d'), r'a\%b\_c\\d');
    });

    test('"%" hanya cocok dengan catatan yang memuat %', () async {
      expect(await search('%'), ['diskon 50% kopi']);
    });

    test('"_" tidak jadi wildcard satu karakter', () async {
      expect(await search('_'), ['Dana_2 topup']);
    });

    test('"Dana_2" tidak cocok dengan "Dana 2"', () async {
      expect(await search('Dana_2'), ['Dana_2 topup']);
      expect(await search('dana_2'), ['Dana_2 topup']); // tetap tak peka huruf
    });

    test(r'"\" dicari apa adanya', () async {
      expect(await search(r'C:\temp'), [r'path C:\temp']);
      expect(await search(r'\'), [r'path C:\temp']);
    });

    test('pencarian biasa tetap jalan (nama dompet)', () async {
      expect(await search('cash'), hasLength(5));
    });
  });

  group('TxFilter.copyWith', () {
    final full = TxFilter(
      query: 'kopi',
      type: TxType.expense,
      source: TxSource.auto,
      walletId: 1,
      categoryId: 2,
      from: DateTime(2026, 3),
      to: DateTime(2026, 4),
      limit: 20,
      offset: 40,
    );

    test('tanpa argumen → sama (== & hashCode)', () {
      final c = full.copyWith();
      expect(c, full);
      expect(c.hashCode, full.hashCode);
    });

    test('mengganti nilai tetap bisa', () {
      final c = full.copyWith(type: TxType.income, walletId: 3, offset: 0);
      expect(c.type, TxType.income);
      expect(c.walletId, 3);
      expect(c.offset, 0);
      expect(c.source, TxSource.auto);
    });

    test('null eksplisit mengosongkan filter', () {
      final c = full.copyWith(
        query: '',
        type: null,
        source: null,
        walletId: null,
        categoryId: null,
        from: null,
        to: null,
      );
      expect(c, const TxFilter(limit: 20, offset: 40));
      expect(c.hashCode, const TxFilter(limit: 20, offset: 40).hashCode);
      // Hanya satu field yang dikosongkan.
      final onlyType = full.copyWith(type: null);
      expect(onlyType.type, isNull);
      expect(onlyType.source, TxSource.auto);
      expect(onlyType.from, DateTime(2026, 3));
      expect(onlyType == full, isFalse);
    });

    test('cleared() mereset semua filter, limit/offset tetap', () {
      expect(full.cleared(), const TxFilter(limit: 20, offset: 40));
    });
  });

  group('Streak berjendela', () {
    Future<void> addDays(DateTime first, int count) => db.batch((b) {
          b.insertAll(db.transactions, [
            for (var i = 0; i < count; i++)
              TransactionsCompanion.insert(
                  type: TxType.expense,
                  amount: 1,
                  walletId: cashId,
                  date: DateTime(first.year, first.month, first.day + i, 8)),
          ]);
        });

    test('streak > jendela 400 hari tetap dihitung penuh', () async {
      final first = DateTime(2025, 1, 1);
      await addDays(first, 450);
      final last = DateTime(2025, 1, 450, 20);
      expect(await txs.watchStreak(() => last).first, 450);
    });

    test('streak tepat 400 & 399 hari', () async {
      final first = DateTime(2025, 1, 1);
      await addDays(first, 400);
      expect(
          await txs.watchStreak(() => DateTime(2025, 1, 400, 20)).first, 400);
      // Hari ini kosong, kemarin ada → tetap 400 (dari kemarin).
      expect(
          await txs.watchStreak(() => DateTime(2025, 1, 401, 20)).first, 400);
      // Transaksi lama di luar jendela tidak mengubah streak pendek.
      await (db.delete(db.transactions)
            ..where((t) => t.date.equals(DateTime(2025, 1, 2, 8))))
          .go();
      expect(
          await txs.watchStreak(() => DateTime(2025, 1, 400, 20)).first, 398);
    });
  });
}
