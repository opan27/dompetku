// Aturan data M1: kategori sesuai tipe, dompet arsip, jatuh tempo lokal,
// grup Riwayat per hari, jumlah transaksi, provider M1, reset & snapshot.
import 'dart:io';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

const danaId = 4;
const lainnyaId = 8;

void main() {
  late AppDatabase db;
  late TransactionRepository txs;
  late WalletRepository wallets;
  late CategoryRepository cats;
  final d = DateTime(2026, 12, 8, 10);

  setUp(() {
    db = newTestDb();
    txs = TransactionRepository(db);
    wallets = WalletRepository(db);
    cats = CategoryRepository(db);
  });
  tearDown(() => db.close());

  Matcher rejects(String part) => throwsA(isA<TxValidationException>()
      .having((e) => e.message, 'message', contains(part)));

  group('validasi kategori sesuai tipe', () {
    test('pengeluaran dengan kategori pemasukan ditolak', () async {
      await expectLater(
          txs.add(
              type: TxType.expense,
              amount: 1000,
              walletId: cashId,
              categoryId: gajiId),
          rejects('kategori pengeluaran'));
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('pemasukan dengan kategori pengeluaran ditolak', () async {
      await expectLater(
          txs.add(
              type: TxType.income,
              amount: 1000,
              walletId: cashId,
              categoryId: makanId),
          rejects('kategori pemasukan'));
    });

    test('kategori cocok diterima', () async {
      await txs.add(
          type: TxType.expense,
          amount: 1000,
          walletId: cashId,
          categoryId: makanId);
      await txs.add(
          type: TxType.income,
          amount: 2000,
          walletId: cashId,
          categoryId: gajiId);
      expect(await db.select(db.transactions).get(), hasLength(2));
    });

    test('kategori yang tidak ada ditolak', () async {
      await expectLater(
          txs.add(
              type: TxType.expense,
              amount: 1000,
              walletId: cashId,
              categoryId: 999),
          rejects('Kategorinya sudah nggak ada'));
    });

    test('transfer tetap tanpa kategori (kategori diabaikan)', () async {
      final id = await txs.add(
          type: TxType.transfer,
          amount: 500,
          walletId: cashId,
          toWalletId: bcaId,
          categoryId: gajiId);
      expect((await txs.getById(id))!.categoryId, isNull);
    });

    test('edit ke kategori beda tipe ditolak', () async {
      final id = await txs.add(
          type: TxType.expense,
          amount: 1000,
          walletId: cashId,
          categoryId: makanId);
      final tx = (await txs.getById(id))!;
      await expectLater(
          txs.update(tx.copyWith(categoryId: const Value(gajiId))),
          throwsA(isA<TxValidationException>()));
      await expectLater(txs.update(tx.copyWith(type: TxType.income)),
          throwsA(isA<TxValidationException>()));
      await txs.update(
          tx.copyWith(type: TxType.income, categoryId: const Value(gajiId)));
      expect((await txs.getById(id))!.type, TxType.income);
    });

    test('dompet yang tidak ada ditolak dengan pesan ramah', () async {
      await expectLater(txs.add(type: TxType.expense, amount: 1, walletId: 99),
          rejects('Dompetnya nggak ketemu'));
      await expectLater(
          txs.transfer(fromWalletId: cashId, toWalletId: 99, amount: 1),
          rejects('Dompet tujuannya nggak ketemu'));
    });

    test('tipe kategori yang sudah dipakai tidak bisa diganti', () async {
      await txs.add(
          type: TxType.expense,
          amount: 1000,
          walletId: cashId,
          categoryId: makanId);
      final makan = (await cats.getById(makanId))!;
      await expectLater(cats.update(makan.copyWith(type: TxType.income)),
          throwsA(isA<InvalidInputException>()));
      // Ganti nama tetap boleh.
      await cats.update(makan.copyWith(name: 'Jajan'));
      expect((await cats.getById(makanId))!.name, 'Jajan');
      // Kategori yang belum dipakai boleh ganti tipe.
      final kos = (await cats.getById(3))!;
      await cats.update(kos.copyWith(type: TxType.income));
      expect((await cats.getById(3))!.type, TxType.income);
    });
  });

  group('dompet arsip', () {
    test('transaksi baru dari/ke dompet arsip ditolak', () async {
      await wallets.setArchived(danaId, true);
      await expectLater(
          txs.add(type: TxType.expense, amount: 1000, walletId: danaId),
          rejects('diarsipkan'));
      await expectLater(
          txs.transfer(fromWalletId: cashId, toWalletId: danaId, amount: 1),
          rejects('diarsipkan'));
      await expectLater(
          txs.transfer(fromWalletId: danaId, toWalletId: cashId, amount: 1),
          rejects('diarsipkan'));
    });

    test('edit transaksi lama di dompet arsip tetap boleh', () async {
      final id = await txs.add(
          type: TxType.expense,
          amount: 1000,
          walletId: danaId,
          categoryId: makanId);
      final tId = await txs.transfer(
          fromWalletId: cashId, toWalletId: danaId, amount: 300);
      await wallets.setArchived(danaId, true);

      final tx = (await txs.getById(id))!;
      await txs.update(tx.copyWith(amount: 1500, note: 'revisi'));
      expect((await txs.getById(id))!.amount, 1500);
      final tr = (await txs.getById(tId))!;
      await txs.update(tr.copyWith(amount: 400));
      expect((await txs.getById(tId))!.amount, 400);
    });

    test('memindah transaksi ke dompet arsip lain ditolak saat edit', () async {
      final id =
          await txs.add(type: TxType.expense, amount: 1000, walletId: cashId);
      await wallets.setArchived(danaId, true);
      final tx = (await txs.getById(id))!;
      await expectLater(
          txs.update(tx.copyWith(walletId: danaId)), rejects('diarsipkan'));
    });

    test('urungkan hapus (restore) tetap jalan walau dompet diarsipkan',
        () async {
      final id =
          await txs.add(type: TxType.expense, amount: 1000, walletId: danaId);
      final deleted = await txs.delete(id);
      await wallets.setArchived(danaId, true);
      await txs.restore(deleted!);
      expect(await txs.getById(id), isNotNull);
    });

    test('edit transaksi yang sudah dihapus ditolak', () async {
      final id =
          await txs.add(type: TxType.expense, amount: 1000, walletId: cashId);
      final tx = (await txs.delete(id))!;
      await expectLater(txs.update(tx), rejects('sudah nggak ada'));
    });
  });

  group('jatuh tempo waktu lokal', () {
    DebtView debt(DateTime? due, {int paid = 0}) => DebtView(Debt(
        id: 1,
        person: 'Budi',
        direction: DebtDirection.theyOweMe,
        amount: 100000,
        paid: paid,
        note: '',
        dueDate: due,
        createdAt: DateTime(2026)));

    test('tanpa tanggal → null & tidak dekat', () {
      expect(debt(null).daysUntilDue(d), isNull);
      expect(debt(null).isDueSoon(d), isFalse);
    });

    test('selisih hari kalender, jam diabaikan', () {
      final today = DateTime(2026, 12, 8, 23, 59);
      expect(debt(DateTime(2026, 12, 9, 0, 1)).daysUntilDue(today), 1);
      expect(debt(DateTime(2026, 12, 8)).daysUntilDue(today), 0);
      expect(debt(DateTime(2026, 12, 7, 23, 59)).daysUntilDue(today), -1);
      expect(debt(DateTime(2027, 1, 1)).daysUntilDue(today), 24);
    });

    test('tengah malam: 00.00 tepat dihitung hari baru', () {
      final midnight = DateTime(2026, 12, 9);
      expect(debt(DateTime(2026, 12, 12, 23, 59)).daysUntilDue(midnight), 3);
      expect(debt(DateTime(2026, 12, 12, 23, 59)).isDueSoon(midnight), isTrue);
      expect(debt(DateTime(2026, 12, 13)).isDueSoon(midnight), isFalse);
      final justBefore = DateTime(2026, 12, 8, 23, 59, 59, 999);
      expect(debt(DateTime(2026, 12, 9)).daysUntilDue(justBefore), 1);
    });

    test('input UTC dinormalisasi ke hari kalender lokal', () {
      final dueLocal = DateTime(2026, 12, 10, 0, 30);
      final todayLocal = DateTime(2026, 12, 8, 23, 30);
      const expected = 2;
      expect(debt(dueLocal.toUtc()).daysUntilDue(todayLocal.toUtc()), expected);
      expect(debt(dueLocal).daysUntilDue(todayLocal.toUtc()), expected);
      expect(debt(dueLocal.toUtc()).daysUntilDue(todayLocal), expected);
    });

    test('lewat jatuh tempo tetap "dekat" kecuali sudah lunas', () {
      final due = DateTime(2026, 12, 1);
      expect(debt(due).isDueSoon(d), isTrue);
      expect(debt(due, paid: 100000).isDueSoon(d), isFalse);
    });
  });

  group('Riwayat: grup per hari & jumlah', () {
    test('grup per hari lokal + total bersih tanpa transfer', () async {
      await txs.add(
          type: TxType.expense,
          amount: 20000,
          walletId: cashId,
          categoryId: makanId,
          date: DateTime(2026, 12, 8, 23, 59));
      await txs.add(
          type: TxType.income,
          amount: 50000,
          walletId: cashId,
          categoryId: gajiId,
          date: DateTime(2026, 12, 8, 0, 0));
      await txs.transfer(
          fromWalletId: cashId,
          toWalletId: bcaId,
          amount: 9999,
          date: DateTime(2026, 12, 8, 12));
      await txs.add(
          type: TxType.expense,
          amount: 5000,
          walletId: cashId,
          date: DateTime(2026, 12, 7, 23, 59));

      final list = await txs.getTransactions(const TxFilter());
      final groups = groupTxByDay(list);
      expect(groups.map((g) => g.day),
          [DateTime(2026, 12, 8), DateTime(2026, 12, 7)]);
      expect(groups[0].items, hasLength(3));
      expect(groups[0].income, 50000);
      expect(groups[0].expense, 20000);
      expect(groups[0].net, 30000);
      expect(groups[1].net, -5000);
      expect(groupTxByDay(const []), isEmpty);
    });

    test('watchCount mengabaikan limit/offset tapi ikut filter', () async {
      for (var i = 1; i <= 7; i++) {
        await txs.add(
            type: i.isEven ? TxType.income : TxType.expense,
            amount: i * 1000,
            walletId: cashId,
            note: i == 3 ? 'bakso' : '',
            date: d.subtract(Duration(days: i)));
      }
      expect(await txs.watchCount(const TxFilter(limit: 2)).first, 7);
      expect(
          await txs.watchCount(const TxFilter(type: TxType.income)).first, 3);
      expect(await txs.watchCount(const TxFilter(query: 'bak')).first, 1);
    });
  });

  group('provider M1', () {
    late ProviderContainer c;
    setUp(() {
      c = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => d),
      ]);
    });
    tearDown(() => c.dispose());

    Future<T> read<T>(ProviderListenable<AsyncValue<T>> p) async {
      final sub = c.listen(p, (_, __) {});
      addTearDown(sub.close);
      for (var i = 0; i < 50; i++) {
        final v = c.read(p);
        if (v.hasValue) return v.requireValue;
        if (v.hasError) throw v.error!;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      throw StateError('provider tidak memberi nilai');
    }

    test('archivedWalletsProvider & walletProvider', () async {
      await wallets.setArchived(danaId, true);
      final archived = await read(archivedWalletsProvider);
      expect(archived.map((w) => w.id), [danaId]);
      final dana = await read(walletProvider(danaId));
      expect(dana!.wallet.archived, isTrue);
      expect(await read(walletProvider(999)), isNull);
    });

    test('walletChoicesProvider: aktif + dompet arsip transaksi lama',
        () async {
      await wallets.setArchived(danaId, true);
      final baru = await read(walletChoicesProvider((from: null, to: null)));
      expect(baru.map((w) => w.id), [1, 2, 3]);
      final edit = await read(walletChoicesProvider((from: danaId, to: null)));
      expect(edit.map((w) => w.id), [1, 2, 3, 4]);
    });

    test('categoryProvider, transactionDaysProvider, transactionCountProvider',
        () async {
      expect((await read(categoryProvider(lainnyaId)))!.name, 'Lainnya');
      await txs.add(
          type: TxType.expense, amount: 1000, walletId: cashId, date: d);
      await txs.add(
          type: TxType.expense,
          amount: 2000,
          walletId: cashId,
          date: d.subtract(const Duration(days: 1)));
      final days = await read(transactionDaysProvider(const TxFilter()));
      expect(days, hasLength(2));
      expect(days.first.net, -1000);
      expect(await read(transactionCountProvider(const TxFilter(limit: 1))), 2);
    });
  });

  group('pemeliharaan data', () {
    test('resetAllData mengosongkan semua & seed ulang dengan id dari 1',
        () async {
      final w = await wallets.add(name: 'Jago', kind: WalletKind.bank);
      await txs.add(type: TxType.expense, amount: 1000, walletId: w);
      await SettingsRepository(db).setBool(SettingKeys.hideBalance, true);
      await db
          .into(db.goals)
          .insert(GoalsCompanion.insert(name: 'HP', target: 1));

      await db.resetAllData();

      expect(await db.select(db.transactions).get(), isEmpty);
      expect(await db.select(db.goals).get(), isEmpty);
      expect(await db.select(db.settings).get(), isEmpty);
      final ws = await db.select(db.wallets).get();
      expect(ws.map((w) => w.id), [1, 2, 3, 4]);
      expect((await db.select(db.categories).get()).map((c) => c.id),
          [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    });

    test('exportSnapshot menulis salinan DB yang bisa dibuka', () async {
      await txs.add(type: TxType.expense, amount: 4321, walletId: cashId);
      final dir = await Directory.systemTemp.createTemp('dompetku_snap');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}${Platform.pathSeparator}backup.sqlite';
      await db.exportSnapshot(path);

      final copy = AppDatabase(NativeDatabase(File(path)));
      final rows = await copy.select(copy.transactions).get();
      expect(rows.single.amount, 4321);
      await copy.close();
    });
  });
}
