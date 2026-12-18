// ReceiptRepository: simpan per kategori + piutang (1 transaksi DB), ubah
// (replace) termasuk piutang yang sudah dicicil, hapus + urungkan persis,
// memori & saran kategori, nama debitur, saran dompet, validasi.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/models.dart';
import 'package:dompetku/data/repositories/category_repository.dart';
import 'package:dompetku/data/repositories/debt_repository.dart';
import 'package:dompetku/data/repositories/receipt_repository.dart';
import 'package:dompetku/data/repositories/transaction_repository.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late ReceiptRepository repo;
  late int rumahId;
  var now = DateTime(2026, 12, 18, 10);
  final bought = DateTime(2026, 12, 17, 19, 30);

  setUp(() async {
    db = newTestDb();
    repo = ReceiptRepository(db, clock: () => now);
    // Seed v6: "Kebutuhan rumah" (9) & "Lainnya" pengeluaran (10).
    rumahId = (await (db.select(db.categories)
              ..where((c) => c.name.equals('Kebutuhan rumah')))
            .getSingle())
        .id;
  });
  tearDown(() => db.close());

  ReceiptItemDraft item(String name, int price,
          {int? cat, String? person, int qty = 1, bool included = true}) =>
      ReceiptItemDraft(
          name: name,
          qty: qty,
          unitPrice: price,
          lineTotal: qty * price,
          categoryId: cat,
          personName: person,
          included: included);

  /// Contoh desain 14.
  ReceiptDraft designDraft() => ReceiptDraft(
        merchant: 'Indomaret Cikini',
        purchasedAt: bought,
        walletId: bcaId,
        paymentMethod: 'DEBIT BCA',
        items: [
          item('Susu UHT', 12900, cat: makanId),
          item('Roti tawar', 14500, cat: makanId),
          item('Sabun cair', 25400, cat: rumahId),
          item('Tisu', 15000, cat: rumahId),
          item('Kopi botol', 10000, person: 'Andi'),
          item('Permen', 2000, cat: makanId, included: false),
        ],
        discount: 2000,
        receiptTotal: 75800,
        photoPath: '/docs/receipts/1.jpg',
        rawText: 'INDOMARET\n...',
      );

  Future<List<Transaction>> receiptTxs(int id) => (db.select(db.transactions)
        ..where((t) => t.receiptId.equals(id))
        ..orderBy([(t) => OrderingTerm.asc(t.id)]))
      .get();

  Future<List<Debt>> receiptDebts(int id) => (db.select(db.debts)
        ..where((t) => t.receiptId.equals(id))
        ..orderBy([(t) => OrderingTerm.asc(t.id)]))
      .get();

  group('saveReceipt', () {
    test('transaksi per kategori + piutang, persis contoh desain', () async {
      final id = await repo.saveReceipt(designDraft());

      final txs = await receiptTxs(id);
      expect(
          txs.map((t) => (
                t.type,
                t.amount,
                t.walletId,
                t.categoryId,
                t.source,
                t.date,
                t.note
              )),
          [
            (
              TxType.expense,
              26696,
              bcaId,
              makanId,
              TxSource.ocr,
              bought,
              'Susu UHT, Roti tawar'
            ),
            (
              TxType.expense,
              39361,
              bcaId,
              rumahId,
              TxSource.ocr,
              bought,
              'Sabun cair, Tisu'
            ),
          ]);
      final debts = await receiptDebts(id);
      expect(
          debts.map((d) => (d.person, d.direction, d.amount, d.paid, d.note)), [
        (
          'Andi',
          DebtDirection.theyOweMe,
          9743,
          0,
          'Struk Indomaret Cikini: Kopi botol'
        ),
      ]);

      final r = await db.select(db.receipts).getSingle();
      expect(r.id, id);
      expect((r.subtotal, r.discount, r.tax, r.total, r.adjustment),
          (77800, 2000, 0, 75800, 0));
      expect((r.receiptTotal, r.paymentMethod, r.photoPath, r.merchant),
          (75800, 'DEBIT BCA', '/docs/receipts/1.jpg', 'Indomaret Cikini'));
      final items = await (db.select(db.receiptItems)
            ..orderBy([(i) => OrderingTerm.asc(i.id)]))
          .get();
      expect(items, hasLength(6));
      expect(items.last.included, isFalse);
      expect(items[4].personName, 'Andi');

      // Saldo BCA turun pas total struk (transaksi + piutang ber-dompet, v6).
      expect(debts.single.walletId, bcaId);
      final bca = await WalletRepository(db).watchWallet(bcaId).first;
      expect(bca!.balance, -75800);
    });

    test('Σ transaksi + piutang == total dicatat (pajak + penyesuaian)',
        () async {
      final d = designDraft()
        ..tax = 777
        ..adjustment = 13;
      final id = await repo.saveReceipt(d);
      final txSum = (await receiptTxs(id)).fold(0, (a, t) => a + t.amount);
      final debtSum = (await receiptDebts(id)).fold(0, (a, t) => a + t.amount);
      expect(txSum + debtSum, 77800 - 2000 + 777 + 13);
      expect((await db.select(db.receipts).getSingle()).total, txSum + debtSum);
    });

    test('riwayat transaksi membawa receiptId (ikon struk)', () async {
      final id = await repo.saveReceipt(designDraft());
      await TransactionRepository(db)
          .add(type: TxType.expense, amount: 5000, walletId: cashId);
      final list =
          await TransactionRepository(db).getTransactions(const TxFilter());
      expect(list.where((v) => v.tx.receiptId == id), hasLength(2));
      expect(list.where((v) => v.tx.receiptId == null), hasLength(1));
    });

    test('preview = bucket yang akan disimpan', () {
      final p = repo.preview(designDraft());
      expect(p.transactionCount, 2);
      expect(p.expenseTotal, 26696 + 39361);
      expect(p.debtBuckets.single.personName, 'Andi');
      expect(p.debtTotal, 9743);
      expect(p.totals.totalRecorded, 75800);
    });

    test('gagal di tengah → tidak ada yang tersimpan (atomik)', () async {
      // Kategori tak ada → ditolak sebelum menulis apa pun.
      final d = designDraft()..items.add(item('X', 1000, cat: 999));
      await expectLater(
          repo.saveReceipt(d), throwsA(isA<InvalidInputException>()));
      expect(await db.select(db.receipts).get(), isEmpty);
      expect(await db.select(db.transactions).get(), isEmpty);
      expect(await db.select(db.debts).get(), isEmpty);
      expect(await db.select(db.itemCategoryMemory).get(), isEmpty);
    });
  });

  group('validasi', () {
    Future<String> errorOf(ReceiptDraft d) async {
      try {
        await repo.saveReceipt(d);
      } on InvalidInputException catch (e) {
        return e.message;
      }
      fail('harusnya ditolak');
    }

    test('pesan santai', () async {
      expect(
          await errorOf(designDraft()
            ..items = [item('a', 1000, cat: makanId, included: false)]),
          contains('Centang minimal satu item'));
      expect(
          await errorOf(designDraft()
            ..items = [item('a', 1000, cat: makanId)]
            ..discount = 1000),
          contains('masih nol'));
      expect(await errorOf(designDraft()..walletId = 999),
          contains('Dompetnya nggak ketemu'));
      expect(
          await errorOf(
              (designDraft()..discount = 0)..items = [item('a', 1000)]),
          contains('belum dikasih kategori'));
      expect(
          await errorOf((designDraft()..discount = 0)
            ..items = [item('a', 1000, cat: gajiId)]),
          contains('kategori pemasukan'));
      expect(
          await errorOf((designDraft()..discount = 0)
            ..items = [item('  ', 1000, cat: makanId)]),
          contains('belum dikasih nama'));
      expect(await errorOf(designDraft()..discount = -1), contains('minus'));
    });

    test('dompet arsip ditolak untuk struk baru', () async {
      await WalletRepository(db).setArchived(gopayId, true);
      expect(await errorOf(designDraft()..walletId = gopayId),
          contains('diarsipkan'));
    });

    test('item orang boleh tanpa kategori', () async {
      final id = await repo.saveReceipt(designDraft()
        ..items = [item('Kopi', 10000, person: 'Andi')]
        ..discount = 0);
      expect(await receiptTxs(id), isEmpty);
      expect((await receiptDebts(id)).single.amount, 10000);
    });
  });

  group('replace (Ubah)', () {
    test('transaksi, item & piutang lama diganti; id struk tetap', () async {
      final id = await repo.saveReceipt(designDraft());
      final draft = (await repo.loadDraft(id))!;
      expect(draft.id, id);
      expect(draft.items, hasLength(6));
      expect(draft.receiptTotal, 75800);
      draft
        ..merchant = 'Alfamart'
        ..items.removeWhere((i) => i.person != null)
        ..items[0].categoryId = rumahId
        ..discount = 0;

      final again = await repo.saveReceipt(draft, replaceReceiptId: id);
      expect(again, id);
      expect(await db.select(db.receipts).get(), hasLength(1));
      final txs = await receiptTxs(id);
      expect(txs.map((t) => (t.categoryId, t.amount)),
          [(rumahId, 12900 + 25400 + 15000), (makanId, 14500)]);
      expect(await receiptDebts(id), isEmpty);
      expect(await db.select(db.debts).get(), isEmpty);
      expect(await db.select(db.transactions).get(), hasLength(2));
      expect(await db.select(db.receiptItems).get(), hasLength(5));
      expect((await db.select(db.receipts).getSingle()).merchant, 'Alfamart');
    });

    test('piutang yang sudah dicicil dipertahankan & nominalnya di-update',
        () async {
      final id = await repo.saveReceipt(designDraft());
      final debt = (await receiptDebts(id)).single;
      await DebtRepository(db).addPayment(debt.id, 5000, date: now);

      final draft = (await repo.loadDraft(id))!..discount = 0;
      await repo.saveReceipt(draft, replaceReceiptId: id);
      final kept = (await receiptDebts(id)).single;
      expect((kept.id, kept.amount, kept.paid), (debt.id, 10000, 5000));
      expect(await db.select(db.debtPayments).get(), hasLength(1));
    });

    test('bagian orang hilang/kurang dari cicilan → ditolak, data lama utuh',
        () async {
      final id = await repo.saveReceipt(designDraft());
      final debt = (await receiptDebts(id)).single;
      await DebtRepository(db).addPayment(debt.id, 9000, date: now);
      final before = await receiptTxs(id);

      final removed = (await repo.loadDraft(id))!
        ..items.removeWhere((i) => i.person != null);
      await expectLater(
          repo.saveReceipt(removed, replaceReceiptId: id),
          throwsA(isA<InvalidInputException>()
              .having((e) => e.message, 'message', contains('udah dicicil'))));

      final less = (await repo.loadDraft(id))!;
      less.items.firstWhere((i) => i.person != null).lineTotal = 8000;
      await expectLater(
          repo.saveReceipt(less, replaceReceiptId: id),
          throwsA(isA<InvalidInputException>().having(
              (e) => e.message, 'message', contains('Nggak boleh kurang'))));

      expect(await receiptTxs(id), before);
      expect((await receiptDebts(id)).single.amount, 9743);
      expect(await db.select(db.receiptItems).get(), hasLength(6));
    });

    test('struk yang sudah dihapus → ditolak', () async {
      final id = await repo.saveReceipt(designDraft());
      final draft = (await repo.loadDraft(id))!;
      await repo.deleteReceipt(id);
      await expectLater(repo.saveReceipt(draft, replaceReceiptId: id),
          throwsA(isA<InvalidInputException>()));
    });

    test('dompet lama yang kini diarsipkan tetap boleh', () async {
      final id = await repo.saveReceipt(designDraft());
      await WalletRepository(db).setArchived(bcaId, true);
      final draft = (await repo.loadDraft(id))!;
      await repo.saveReceipt(draft, replaceReceiptId: id);
      expect(await receiptTxs(id), hasLength(2));
    });
  });

  group('hapus + urungkan', () {
    test('hapus semua terkait, restore persis sama (termasuk id)', () async {
      final other = await TransactionRepository(db)
          .add(type: TxType.expense, amount: 1000, walletId: cashId);
      final id = await repo.saveReceipt(designDraft());
      final debt = (await receiptDebts(id)).single;
      await DebtRepository(db).addPayment(debt.id, 2000, date: now);

      Future<List<Object>> dump() async => [
            await db.select(db.receipts).get(),
            await db.select(db.receiptItems).get(),
            await db.select(db.transactions).get(),
            await db.select(db.debts).get(),
            await db.select(db.debtPayments).get(),
          ];
      final before = await dump();

      final snap = await repo.deleteReceipt(id);
      expect(snap, isNotNull);
      expect(snap!.photoPath, '/docs/receipts/1.jpg');
      expect(snap.transactions, hasLength(2));
      expect(snap.debts, hasLength(1));
      expect(snap.debtPayments, hasLength(1));
      expect(await db.select(db.receipts).get(), isEmpty);
      expect(await db.select(db.receiptItems).get(), isEmpty);
      expect(
          (await db.select(db.transactions).get()).map((t) => t.id), [other]);
      expect(await db.select(db.debts).get(), isEmpty);
      expect(await db.select(db.debtPayments).get(), isEmpty);

      await repo.restoreReceipt(snap);
      expect(await dump(), before);
    });

    test('struk tidak ada → null', () async {
      expect(await repo.deleteReceipt(42), isNull);
    });
  });

  group('detail & draft', () {
    test('watchReceiptDetail: struk, item, transaksi+kategori, piutang',
        () async {
      final id = await repo.saveReceipt(designDraft());
      final detail = (await repo.watchReceiptDetail(id).first)!;
      expect(detail.id, id);
      expect(detail.items, hasLength(6));
      expect(detail.includedItems, hasLength(5));
      expect(detail.transactions.map((v) => (v.category?.name, v.tx.amount)),
          [('Kebutuhan rumah', 39361), ('Makan', 26696)]);
      expect(detail.debts.single.debt.person, 'Andi');
      expect(detail.wallet?.name, 'BCA');
      expect(detail.totalRecorded, 75800);
    });

    test('watchReceiptDetail ikut berubah & jadi null setelah dihapus',
        () async {
      final id = await repo.saveReceipt(designDraft());
      final stream = repo.watchReceiptDetail(id);
      final expectation = expectLater(
          stream.map((d) => d?.debts.length), emitsInOrder([1, null]));
      await pumpEventQueue();
      await repo.deleteReceipt(id);
      await expectation;
    });

    test('loadDraft memuat semua field', () async {
      final d = designDraft()
        ..tax = 1000
        ..taxIncluded = true
        ..adjustment = 5;
      final id = await repo.saveReceipt(d);
      final loaded = (await repo.loadDraft(id))!;
      expect((
        loaded.merchant,
        loaded.purchasedAt,
        loaded.walletId,
        loaded.paymentMethod,
        loaded.discount,
        loaded.tax,
        loaded.taxIncluded,
        loaded.receiptTotal,
        loaded.adjustment,
        loaded.photoPath,
        loaded.rawText,
      ), (
        d.merchant,
        d.purchasedAt,
        d.walletId,
        d.paymentMethod,
        2000,
        1000,
        true,
        75800,
        5,
        d.photoPath,
        d.rawText,
      ));
      expect(
          loaded.items.map((i) =>
              (i.name, i.lineTotal, i.categoryId, i.personName, i.included)),
          [
            for (final i in d.items)
              (i.name, i.lineTotal, i.categoryId, i.person, i.included)
          ]);
      expect(await repo.loadDraft(999), isNull);
    });
  });

  group('memori & saran kategori', () {
    test('simpan mengisi memori; koreksi terakhir menang', () async {
      await repo.saveReceipt(designDraft());
      expect(await repo.suggestCategory('SUSU UHT 1L'), makanId);

      now = now.add(const Duration(hours: 1));
      await repo.saveReceipt(designDraft()
        ..items = [item('Susu UHT 250ml', 12900, cat: transportId)]
        ..discount = 0);
      expect(await repo.suggestCategory('susu uht'), transportId);
      final mem = await (db.select(db.itemCategoryMemory)
            ..where((m) => m.normalizedName.equals('susu uht')))
          .getSingle();
      expect((mem.categoryId, mem.updatedAt), (transportId, now));
    });

    test('item tidak dicentang tidak diingat', () async {
      await repo.saveReceipt(designDraft());
      expect(
          await (db.select(db.itemCategoryMemory)
                ..where((m) => m.normalizedName.equals('permen')))
              .getSingleOrNull(),
          isNull);
    });

    test('memori → kamus → "Lainnya" → kategori pengeluaran pertama', () async {
      // Kamus: sabun → Kebutuhan rumah.
      expect(await repo.suggestCategory('Sabun Lifebuoy'), rumahId);
      expect(await repo.suggestCategory('Indomie goreng'), makanId);
      // Tidak dikenal → "Lainnya" pengeluaran bawaan v6 (bukan "Lainnya"
      // pemasukan).
      final lainnya = (await (db.select(db.categories)
                ..where((c) =>
                    c.name.equals('Lainnya') &
                    c.type.equalsValue(TxType.expense)))
              .getSingle())
          .id;
      expect(await repo.suggestCategory('Barang ajaib'), lainnya);
      // Tanpa "Lainnya" pengeluaran → pengeluaran pertama (sortOrder).
      await CategoryRepository(db).delete(lainnya);
      expect(await repo.suggestCategory('Barang ajaib'), makanId);
      final lainnya2 = await CategoryRepository(db).add(
          name: 'Lainnya',
          type: TxType.expense,
          icon: 'plus',
          color: '#FFF1A8');
      expect(await repo.suggestCategory('Barang ajaib'), lainnya2);
      // Memori mengalahkan kamus.
      await repo.rememberCategory('Sabun Lifebuoy 85g', transportId);
      expect(await repo.suggestCategory('sabun lifebuoy'), transportId);
      expect(await repo.suggestCategories(['sabun lifebuoy', 'Roti', 'zzz']),
          [transportId, makanId, lainnya2]);
    });

    test('memori kategori yang sudah dihapus diabaikan', () async {
      final tmp = await CategoryRepository(db)
          .add(name: 'Tmp', type: TxType.expense, icon: 'x', color: '#FFF1A8');
      await repo.rememberCategory('Roti', tmp);
      await CategoryRepository(db).delete(tmp);
      expect(await repo.suggestCategory('Roti'), makanId);
    });
  });

  group('debitur & dompet', () {
    test('debtorNames: unik, terbaru dulu, hanya piutang', () async {
      final debts = DebtRepository(db);
      await debts.add(
          person: 'andi', direction: DebtDirection.theyOweMe, amount: 1000);
      await debts.add(
          person: 'Budi', direction: DebtDirection.iOwe, amount: 1000);
      await debts.add(
          person: 'Sari', direction: DebtDirection.theyOweMe, amount: 1000);
      await repo.saveReceipt(designDraft()); // Andi (terbaru)
      expect(await repo.debtorNames(), ['Andi', 'Sari']);
      expect(await repo.watchDebtorNames().first, ['Andi', 'Sari']);
    });

    test('suggestWallet dari metode bayar', () async {
      expect(await repo.suggestWallet('TUNAI'), cashId);
      expect(await repo.suggestWallet('DEBIT BCA'), bcaId);
      expect(await repo.suggestWallet('GOPAY'), gopayId);
      expect(await repo.suggestWallet('QRIS'), cashId); // dompet aktif pertama
    });
  });
}
