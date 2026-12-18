// Migrasi v4 → v5 (scan struk pintar): tabel receipts, receipt_items,
// item_category_memory + kolom receipt_id di transactions & debts. Data lama
// utuh, kolom baru null, gagal di tengah → rollback total, aman diulang.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/repositories/receipt_repository.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v6.dart' as v6;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  final date = DateTime(2026, 12, 1, 9);
  final dateEpoch = date.millisecondsSinceEpoch ~/ 1000;

  int userVersion(InitializedSchema s) =>
      s.rawDatabase.select('PRAGMA user_version').first['user_version'] as int;

  Set<String> names(InitializedSchema s, String type) => s.rawDatabase
      .select('SELECT name FROM sqlite_master WHERE type = ?', [type])
      .map((r) => r['name'] as String)
      .toSet();

  bool hasColumn(InitializedSchema s, String table, String column) =>
      s.rawDatabase
          .select('PRAGMA table_info($table)')
          .any((r) => r['name'] == column);

  const newTables = ['receipts', 'receipt_items', 'item_category_memory'];
  const newIndexes = [
    'idx_transactions_receipt_id',
    'idx_debts_receipt_id',
    'idx_receipt_items_receipt_id',
  ];

  /// DB v4: dompet (termasuk paylater), kategori, belanja & transfer,
  /// piutang dengan cicilan, draft notifikasi yang menunjuk transaksi.
  Future<InitializedSchema> seededV4() async {
    final schema = await verifier.schemaAt(4);
    final old = v4.DatabaseAtV4(schema.newConnection());
    await old.into(old.wallets).insert(v4.WalletsCompanion.insert(
        id: const Value(1),
        name: 'Cash',
        kind: 0,
        initialBalance: const Value(100000)));
    await old.into(old.wallets).insert(
        v4.WalletsCompanion.insert(id: const Value(2), name: 'BCA', kind: 1));
    await old.into(old.wallets).insert(v4.WalletsCompanion.insert(
        id: const Value(3),
        name: 'SPayLater',
        kind: 3,
        creditLimit: const Value(500000),
        dueDay: const Value(25)));
    await old.into(old.categories).insert(v4.CategoriesCompanion.insert(
        id: const Value(1),
        name: 'Makan',
        type: 0,
        icon: 'food',
        color: '#FFDCC7',
        sortOrder: const Value(1)));
    await old.into(old.transactions).insert(v4.TransactionsCompanion.insert(
        id: const Value(10),
        type: 0,
        amount: 25000,
        walletId: 1,
        categoryId: const Value(1),
        note: const Value('bakso'),
        date: dateEpoch,
        source: const Value(2)));
    await old.into(old.transactions).insert(v4.TransactionsCompanion.insert(
        id: const Value(11),
        type: 2,
        amount: 10000,
        walletId: 1,
        toWalletId: const Value(2),
        date: dateEpoch));
    await old.into(old.debts).insert(v4.DebtsCompanion.insert(
        id: const Value(7),
        person: 'Andi',
        direction: 0,
        amount: 50000,
        paid: const Value(20000),
        note: const Value('nonton')));
    await old.into(old.debtPayments).insert(v4.DebtPaymentsCompanion.insert(
        debtId: 7, amount: 20000, date: dateEpoch));
    await old.into(old.notifDrafts).insert(v4.NotifDraftsCompanion.insert(
        packageName: 'com.bca',
        title: 'myBCA',
        body: 'Rp25.000',
        postedAt: dateEpoch,
        type: 0,
        amount: 25000,
        txId: const Value(10),
        status: const Value(1),
        dedupeKey: 'k1'));
    await old.close();
    return schema;
  }

  Future<Object?> openAndCapture(AppDatabase db) async {
    Object? error;
    try {
      await db.customSelect('SELECT 1').get();
    } catch (e) {
      error = e;
    }
    try {
      await db.close();
    } catch (_) {}
    return error;
  }

  void expectStillV4(InitializedSchema schema) {
    expect(userVersion(schema), 4);
    expect(hasColumn(schema, 'transactions', 'receipt_id'), isFalse);
    expect(hasColumn(schema, 'debts', 'receipt_id'), isFalse);
    for (final t in newTables) {
      expect(names(schema, 'table'), isNot(contains(t)));
    }
    for (final i in newIndexes) {
      expect(names(schema, 'index'), isNot(contains(i)));
    }
    expect(
        schema.rawDatabase
            .select('SELECT amount FROM transactions ORDER BY id')
            .map((r) => r['amount']),
        [25000, 10000]);
  }

  test('v4 → v5: skema valid, tabel, kolom & index baru ada', () async {
    final schema = await seededV4();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    await db.close();

    expect(userVersion(schema), 6);
    expect(names(schema, 'table'), containsAll(newTables));
    expect(names(schema, 'index'), containsAll(newIndexes));
    expect(hasColumn(schema, 'transactions', 'receipt_id'), isTrue);
    expect(hasColumn(schema, 'debts', 'receipt_id'), isTrue);
    expect(names(schema, 'table').where((n) => n.startsWith('tmp_')), isEmpty);
  });

  test('v4 → v5: data lama utuh, receipt_id null, saldo sama', () async {
    final schema = await seededV4();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    final txs = await (db.select(db.transactions)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    expect(
        txs.map((t) => (
              t.id,
              t.type,
              t.amount,
              t.walletId,
              t.toWalletId,
              t.source,
              t.receiptId
            )),
        [
          (10, TxType.expense, 25000, 1, null, TxSource.ocr, null),
          (11, TxType.transfer, 10000, 1, 2, TxSource.manual, null),
        ]);
    expect(txs.first.note, 'bakso');
    expect(txs.first.date, date);

    final debt = await db.select(db.debts).getSingle();
    expect((debt.id, debt.person, debt.amount, debt.paid, debt.note),
        (7, 'Andi', 50000, 20000, 'nonton'));
    expect(debt.receiptId, isNull);
    expect(await db.select(db.debtPayments).get(), hasLength(1));
    expect((await db.select(db.notifDrafts).getSingle()).txId, 10);

    final wallets = await WalletRepository(db).watchWallets().first;
    expect(wallets.map((w) => (w.name, w.balance)),
        [('Cash', 65000), ('BCA', 10000), ('SPayLater', 0)]);
    expect(wallets.last.wallet.creditLimit, 500000);

    expect(await db.select(db.receipts).get(), isEmpty);
    expect(await db.select(db.receiptItems).get(), isEmpty);
    expect(await db.select(db.itemCategoryMemory).get(), isEmpty);
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(fk.read<int>('foreign_keys'), 1);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);

    // Struk bisa disimpan setelah migrasi.
    final id = await ReceiptRepository(db).saveReceipt(ReceiptDraft(
      merchant: 'Indomaret',
      purchasedAt: date,
      walletId: 1,
      items: [ReceiptItemDraft(name: 'Susu', unitPrice: 12000, categoryId: 1)],
    ));
    final saved = await (db.select(db.transactions)
          ..where((t) => t.receiptId.equals(id)))
        .getSingle();
    expect(saved.amount, 12000);
    await db.close();

    final newDb = v6.DatabaseAtV6(schema.newConnection());
    expect(await newDb.select(newDb.receipts).get(), hasLength(1));
    await newDb.close();
  });

  for (final from in [1, 2, 3]) {
    test('v$from → v5 sekaligus valid', () async {
      final schema = await verifier.schemaAt(from);
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      await db.close();
      expect(userVersion(schema), 6);
      expect(names(schema, 'table'), containsAll(newTables));
      expect(names(schema, 'index'), containsAll(newIndexes));
    });
  }

  group('app mati di tengah migrasi v5 (hook melempar)', () {
    for (final step in [
      'v5:tables',
      'v5:addColumn',
      'v5:indexes',
      'foreign_key_check',
    ]) {
      test('gagal setelah "$step" → rollback ke v4, buka ulang berhasil',
          () async {
        final schema = await seededV4();
        final steps = <String>[];
        final crashing = AppDatabase(schema.newConnection())
          ..debugMigrationHook = (s) async {
            steps.add(s);
            if (s == step) throw StateError('simulasi crash di $s');
          };
        expect(await openAndCapture(crashing), isA<StateError>());
        expect(steps, contains(step));
        expectStillV4(schema);

        final db = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(db, 6);
        expect(await db.select(db.transactions).get(), hasLength(2));
        expect((await db.select(db.debts).getSingle()).paid, 20000);
        await db.close();
        expect(userVersion(schema), 6);
      });
    }
  });

  group('idempoten', () {
    Future<InitializedSchema> migratedWithReceipt() async {
      final schema = await seededV4();
      final first = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(first, 6);
      await ReceiptRepository(first).saveReceipt(ReceiptDraft(
        merchant: 'Alfamart',
        purchasedAt: date,
        walletId: 1,
        items: [
          ReceiptItemDraft(name: 'Roti', unitPrice: 15000, categoryId: 1),
          ReceiptItemDraft(name: 'Teh', unitPrice: 5000, personName: 'Budi'),
        ],
      ));
      await first.close();
      return schema;
    }

    Future<void> expectReceiptKept(AppDatabase db) async {
      final receipt = await db.select(db.receipts).getSingle();
      expect(receipt.merchant, 'Alfamart');
      expect(await db.select(db.receiptItems).get(), hasLength(2));
      final tx = await (db.select(db.transactions)
            ..where((t) => t.receiptId.isNotNull()))
          .getSingle();
      expect((tx.amount, tx.receiptId), (15000, receipt.id));
      final debt = await (db.select(db.debts)
            ..where((d) => d.receiptId.isNotNull()))
          .getSingle();
      expect((debt.person, debt.amount, debt.receiptId),
          ('Budi', 5000, receipt.id));
      expect(await db.select(db.itemCategoryMemory).get(), isNotEmpty);
    }

    test('skema sudah v5 tapi user_version 4 → aman diulang, data struk utuh',
        () async {
      final schema = await migratedWithReceipt();
      schema.rawDatabase.execute('PRAGMA user_version = 4');
      final again = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(again, 6);
      await expectReceiptKept(again);
      await again.close();
    });

    test(
        'skema sudah v5 tapi user_version 2 → rebuild v3 tidak membuang '
        'receipt_id', () async {
      final schema = await migratedWithReceipt();
      schema.rawDatabase.execute('PRAGMA user_version = 2');
      final again = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(again, 6);
      await expectReceiptKept(again);
      await again.close();
      expect(userVersion(schema), 6);
    });
  });

  group('tabel struk (DB baru)', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<int> insertReceipt() =>
        db.into(db.receipts).insert(ReceiptsCompanion.insert(
            purchasedAt: date, walletId: 1, subtotal: 10000, total: 10000));

    test('hapus struk → item ikut terhapus, receipt_id transaksi/debt null',
        () async {
      final r = await insertReceipt();
      await db.into(db.receiptItems).insert(ReceiptItemsCompanion.insert(
          receiptId: r, name: 'Susu', unitPrice: 10000, lineTotal: 10000));
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
          type: TxType.expense,
          amount: 10000,
          walletId: 1,
          date: date,
          receiptId: Value(r)));
      await db.into(db.debts).insert(DebtsCompanion.insert(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 5000,
          receiptId: Value(r)));

      await (db.delete(db.receipts)..where((x) => x.id.equals(r))).go();
      expect(await db.select(db.receiptItems).get(), isEmpty);
      expect((await db.select(db.transactions).getSingle()).receiptId, isNull);
      expect((await db.select(db.debts).getSingle()).receiptId, isNull);
    });

    test('hapus kategori → kategori item null, memori ikut terhapus', () async {
      final r = await insertReceipt();
      final cat = await db.into(db.categories).insert(
          CategoriesCompanion.insert(
              name: 'Tmp', type: TxType.expense, icon: 'x', color: '#FFF'));
      await db.into(db.receiptItems).insert(ReceiptItemsCompanion.insert(
          receiptId: r,
          name: 'Sabun',
          unitPrice: 10000,
          lineTotal: 10000,
          categoryId: Value(cat)));
      await db.into(db.itemCategoryMemory).insert(
          ItemCategoryMemoryCompanion.insert(
              normalizedName: 'sabun', categoryId: cat, updatedAt: date));
      await (db.delete(db.categories)..where((c) => c.id.equals(cat))).go();
      expect((await db.select(db.receiptItems).getSingle()).categoryId, isNull);
      expect(await db.select(db.itemCategoryMemory).get(), isEmpty);
    });

    test('dompet yang dipakai struk dianggap terpakai', () async {
      final w =
          await WalletRepository(db).add(name: 'Tmp', kind: WalletKind.bank);
      await db.into(db.receipts).insert(ReceiptsCompanion.insert(
          purchasedAt: date, walletId: w, subtotal: 1, total: 1));
      expect(await WalletRepository(db).isInUse(w), isTrue);
    });

    test('resetAllData ikut mengosongkan tabel struk', () async {
      final r = await insertReceipt();
      await db.into(db.receiptItems).insert(ReceiptItemsCompanion.insert(
          receiptId: r, name: 'Susu', unitPrice: 10000, lineTotal: 10000));
      await db.into(db.itemCategoryMemory).insert(
          ItemCategoryMemoryCompanion.insert(
              normalizedName: 'susu', categoryId: 1, updatedAt: date));
      await db.resetAllData();
      expect(await db.select(db.receipts).get(), isEmpty);
      expect(await db.select(db.receiptItems).get(), isEmpty);
      expect(await db.select(db.itemCategoryMemory).get(), isEmpty);
      expect(await db.select(db.wallets).get(), hasLength(4));
    });
  });
}
