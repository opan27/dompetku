// Migrasi v5 → v6: debts.wallet_id + created_at, debt_payments.wallet_id,
// receipts.has_time, kategori pengeluaran "Kebutuhan rumah" & "Lainnya".
// Data lama utuh, wallet_id lama NULL (saldo tidak berubah retroaktif),
// gagal di tengah → rollback total, aman diulang.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v5.dart' as v5;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  int epoch(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
  final withTime = DateTime(2026, 12, 1, 9, 30);
  final midnight = DateTime(2026, 12, 2);
  final payDate = DateTime(2026, 12, 3, 10);

  int userVersion(InitializedSchema s) =>
      s.rawDatabase.select('PRAGMA user_version').first['user_version'] as int;

  bool hasColumn(InitializedSchema s, String table, String column) =>
      s.rawDatabase
          .select('PRAGMA table_info($table)')
          .any((r) => r['name'] == column);

  /// DB v5: Cash (100.000) & BCA, kategori Makan + Lainnya (pemasukan) +
  /// [extraCategory] opsional, struk jam 09.30 & struk 00.00, piutang struk
  /// (dicicil 5.000), piutang manual tanpa cicilan.
  Future<InitializedSchema> seededV5({String? extraCategory}) async {
    final schema = await verifier.schemaAt(5);
    final old = v5.DatabaseAtV5(schema.newConnection());
    await old.into(old.wallets).insert(v5.WalletsCompanion.insert(
        id: const Value(1),
        name: 'Cash',
        kind: 0,
        initialBalance: const Value(100000)));
    await old.into(old.wallets).insert(
        v5.WalletsCompanion.insert(id: const Value(2), name: 'BCA', kind: 1));
    await old.into(old.categories).insert(v5.CategoriesCompanion.insert(
        id: const Value(1),
        name: 'Makan',
        type: 0,
        icon: 'food',
        color: '#FFDCC7',
        sortOrder: const Value(1)));
    await old.into(old.categories).insert(v5.CategoriesCompanion.insert(
        id: const Value(2),
        name: 'Lainnya',
        type: 1,
        icon: 'plus',
        color: '#FFF1A8',
        sortOrder: const Value(2)));
    if (extraCategory != null) {
      await old.into(old.categories).insert(v5.CategoriesCompanion.insert(
          id: const Value(3),
          name: extraCategory,
          type: 0,
          icon: 'home',
          color: '#C9F2D0',
          sortOrder: const Value(3)));
    }
    await old.into(old.receipts).insert(v5.ReceiptsCompanion.insert(
        id: const Value(1),
        merchant: const Value('Indomaret'),
        purchasedAt: epoch(withTime),
        walletId: 2,
        subtotal: 30000,
        total: 30000));
    await old.into(old.receipts).insert(v5.ReceiptsCompanion.insert(
        id: const Value(2),
        merchant: const Value('Alfamart'),
        purchasedAt: epoch(midnight),
        walletId: 2,
        subtotal: 10000,
        total: 10000));
    await old.into(old.transactions).insert(v5.TransactionsCompanion.insert(
        id: const Value(10),
        type: 0,
        amount: 20000,
        walletId: 2,
        categoryId: const Value(1),
        date: epoch(withTime),
        source: const Value(3),
        receiptId: const Value(1)));
    await old.into(old.debts).insert(v5.DebtsCompanion.insert(
        id: const Value(7),
        person: 'Andi',
        direction: 0,
        amount: 10000,
        paid: const Value(5000),
        receiptId: const Value(1)));
    await old.into(old.debts).insert(v5.DebtsCompanion.insert(
        id: const Value(8), person: 'Budi', direction: 1, amount: 40000));
    await old.into(old.debtPayments).insert(v5.DebtPaymentsCompanion.insert(
        debtId: 7, amount: 5000, date: epoch(payDate)));
    await old.close();
    return schema;
  }

  Future<List<(String, int)>> expenseCategories(AppDatabase db) async =>
      (await (db.select(db.categories)
                ..where((c) => c.type.equalsValue(TxType.expense))
                ..orderBy([(c) => OrderingTerm.asc(c.id)]))
              .get())
          .map((c) => (c.name, c.sortOrder))
          .toList();

  test('v5 → v6: skema valid, kolom baru ada', () async {
    final schema = await seededV5();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    await db.close();
    expect(userVersion(schema), 6);
    expect(hasColumn(schema, 'debts', 'wallet_id'), isTrue);
    expect(hasColumn(schema, 'debts', 'created_at'), isTrue);
    expect(hasColumn(schema, 'debt_payments', 'wallet_id'), isTrue);
    expect(hasColumn(schema, 'receipts', 'has_time'), isTrue);
  });

  test('v5 → v6: data utuh, wallet_id null, saldo tidak berubah', () async {
    final schema = await seededV5();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    final debts = await (db.select(db.debts)
          ..orderBy([(d) => OrderingTerm.asc(d.id)]))
        .get();
    expect(
        debts.map((d) =>
            (d.id, d.person, d.amount, d.paid, d.receiptId, d.walletId)),
        [
          (7, 'Andi', 10000, 5000, 1, null),
          (8, 'Budi', 40000, 0, null, null),
        ]);
    // created_at: tanggal struk asal; tanpa struk & cicilan → waktu migrasi.
    expect(debts.first.createdAt, withTime);
    expect(
        debts.last.createdAt
            .isAfter(DateTime.now().subtract(const Duration(minutes: 5))),
        isTrue);
    final pay = await db.select(db.debtPayments).getSingle();
    expect((pay.amount, pay.date, pay.walletId), (5000, payDate, null));

    // Saldo sama dengan rumus lama (utang lama tidak menyentuh saldo).
    final wallets = await WalletRepository(db).watchWallets().first;
    expect(wallets.map((w) => (w.name, w.balance)),
        [('Cash', 100000), ('BCA', -20000)]);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    await db.close();
  });

  test('v5 → v6: has_time dari jam lama (00.00 = tanpa jam)', () async {
    final schema = await seededV5();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    final receipts = await (db.select(db.receipts)
          ..orderBy([(r) => OrderingTerm.asc(r.id)]))
        .get();
    expect(receipts.map((r) => (r.id, r.hasTime, r.purchasedAt)),
        [(1, true, withTime), (2, false, midnight)]);
    await db.close();
  });

  test('v5 → v6: kategori pengeluaran baru, "Lainnya" pemasukan tetap',
      () async {
    final schema = await seededV5();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    expect(await expenseCategories(db),
        [('Makan', 1), ('Kebutuhan rumah', 3), ('Lainnya', 4)]);
    final income = await (db.select(db.categories)
          ..where((c) => c.type.equalsValue(TxType.income)))
        .getSingle();
    expect((income.id, income.name), (2, 'Lainnya'));
    await db.close();
  });

  test('v5 → v6: kategori yang sudah ada (beda huruf/spasi) tidak diduplikat',
      () async {
    final schema = await seededV5(extraCategory: ' kebutuhan Rumah ');
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    expect(await expenseCategories(db),
        [('Makan', 1), (' kebutuhan Rumah ', 3), ('Lainnya', 4)]);
    await db.close();
  });

  for (final from in [1, 2, 3, 4]) {
    test('v$from → v6 sekaligus valid + kategori baru', () async {
      final schema = await verifier.schemaAt(from);
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      final names = (await expenseCategories(db)).map((c) => c.$1);
      expect(names, containsAll(['Kebutuhan rumah', 'Lainnya']));
      expect(names.where((n) => n == 'Lainnya'), hasLength(1));
      await db.close();
      expect(userVersion(schema), 6);
      expect(hasColumn(schema, 'debts', 'wallet_id'), isTrue);
      expect(hasColumn(schema, 'receipts', 'has_time'), isTrue);
    });
  }

  test('DB baru = hasil migrasi: kategori v6 ada sekali', () async {
    final schema = await verifier.schemaAt(6);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    await db.close();
  });

  group('app mati di tengah migrasi v6 (hook melempar)', () {
    for (final step in [
      'v6:debts',
      'v6:addColumn',
      'v6:categories',
      'foreign_key_check',
    ]) {
      test('gagal setelah "$step" → rollback ke v5, buka ulang berhasil',
          () async {
        final schema = await seededV5();
        final crashing = AppDatabase(schema.newConnection())
          ..debugMigrationHook = (s) async {
            if (s == step) throw StateError('simulasi crash di $s');
          };
        Object? error;
        try {
          await crashing.customSelect('SELECT 1').get();
        } catch (e) {
          error = e;
        }
        try {
          await crashing.close();
        } catch (_) {}
        expect(error, isA<StateError>());
        expect(userVersion(schema), 5);
        expect(hasColumn(schema, 'debts', 'wallet_id'), isFalse);
        expect(hasColumn(schema, 'receipts', 'has_time'), isFalse);
        expect(
            schema.rawDatabase
                .select("SELECT COUNT(*) AS n FROM categories WHERE type = 0")
                .first['n'],
            1);

        final db = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(db, 6);
        expect(await db.select(db.debts).get(), hasLength(2));
        expect((await expenseCategories(db)).length, 3);
        await db.close();
      });
    }
  });

  test('idempoten: skema sudah v6 tapi user_version 5 → aman diulang',
      () async {
    final schema = await seededV5();
    final first = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(first, 6);
    await first.customStatement(
        'UPDATE debts SET wallet_id = 2 WHERE id = 8');
    await first.close();
    schema.rawDatabase.execute('PRAGMA user_version = 5');

    final again = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(again, 6);
    final debt = await (again.select(again.debts)
          ..where((d) => d.id.equals(8)))
        .getSingle();
    expect(debt.walletId, 2);
    expect((await expenseCategories(again)).length, 3);
    final receipts = await again.select(again.receipts).get();
    expect(receipts.map((r) => r.hasTime), [true, false]);
    await again.close();
  });
}
