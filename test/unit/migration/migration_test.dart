// Test migrasi skema Drift. Skema tiap versi ada di drift_schemas/,
// helper di generated/ dibuat dengan:
//   dart run drift_dev schema generate --data-classes --companions drift_schemas/ test/unit/migration/generated/
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v6.dart' as v6;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  Future<Set<String>> namesOf(DatabaseConnectionUser db, String type) async {
    final rows = await db.customSelect(
        'SELECT name FROM sqlite_master WHERE type = ?',
        variables: [Variable.withString(type)]).get();
    return rows.map((r) => r.read<String>('name')).toSet();
  }

  test('skema v4 bermigrasi ke skema terbaru (v5) yang valid', () async {
    final schema = await verifier.schemaAt(4);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    await db.close();
  });

  test('upgrade v1 → terbaru menghasilkan skema valid', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    expect(
      await namesOf(db, 'table'),
      containsAll(
          ['goal_deposits', 'debt_payments', 'recurring_bills', 'settings']),
    );
    expect(
      await namesOf(db, 'index'),
      containsAll([
        'idx_transactions_date',
        'idx_transactions_wallet_id',
        'idx_transactions_category_id',
        'idx_goal_deposits_goal_id',
        'idx_debt_payments_debt_id',
      ]),
    );
    await db.close();
  });

  test('upgrade v1 → terbaru menjaga data lama tetap utuh', () async {
    final schema = await verifier.schemaAt(1);

    // Isi data di DB v1.
    final oldDb = v1.DatabaseAtV1(schema.newConnection());
    await oldDb.into(oldDb.wallets).insert(v1.WalletsCompanion.insert(
        id: const Value(1),
        name: 'Cash',
        kind: 0,
        initialBalance: const Value(50000)));
    await oldDb.into(oldDb.wallets).insert(
        v1.WalletsCompanion.insert(id: const Value(2), name: 'BCA', kind: 1));
    await oldDb.into(oldDb.categories).insert(v1.CategoriesCompanion.insert(
        id: const Value(1),
        name: 'Makan',
        type: 0,
        icon: 'food',
        color: '#FFDCC7'));
    final date = DateTime(2026, 11, 3, 12);
    // Skema hasil generate menyimpan DateTime sebagai detik epoch.
    final dateEpoch = date.millisecondsSinceEpoch ~/ 1000;
    await oldDb.into(oldDb.transactions).insert(v1.TransactionsCompanion.insert(
        type: 0,
        amount: 25000,
        walletId: 1,
        categoryId: const Value(1),
        date: dateEpoch));
    await oldDb.into(oldDb.transactions).insert(v1.TransactionsCompanion.insert(
        type: 2,
        amount: 10000,
        walletId: 1,
        toWalletId: const Value(2),
        date: dateEpoch));
    await oldDb.into(oldDb.budgets).insert(v1.BudgetsCompanion.insert(
        categoryId: 1, month: '2026-11', limitAmount: 500000));
    await oldDb.into(oldDb.goals).insert(v1.GoalsCompanion.insert(
        name: 'Laptop', target: 8000000, saved: const Value(1000000)));
    await oldDb.into(oldDb.debts).insert(
        v1.DebtsCompanion.insert(person: 'Budi', direction: 0, amount: 200000));
    await oldDb.close();

    // Migrasi ke v4 (terbaru) lewat AppDatabase.
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    await db.close();

    // Baca ulang dengan skema terbaru (v6).
    final newDb = v6.DatabaseAtV6(schema.newConnection());
    final wallets = await newDb.select(newDb.wallets).get();
    expect(wallets.map((w) => (w.name, w.initialBalance)),
        [('Cash', 50000), ('BCA', 0)]);
    final txs = await newDb.select(newDb.transactions).get();
    expect(txs, hasLength(2));
    expect(txs.map((t) => t.amount), [25000, 10000]);
    expect(txs[1].toWalletId, 2);
    expect(txs[0].date, dateEpoch);
    expect((await newDb.select(newDb.budgets).getSingle()).limitAmount, 500000);
    expect((await newDb.select(newDb.goals).getSingle()).saved, 1000000);
    expect((await newDb.select(newDb.debts).getSingle()).person, 'Budi');
    // Tabel baru kosong setelah migrasi.
    expect(await newDb.select(newDb.goalDeposits).get(), isEmpty);
    expect(await newDb.select(newDb.settings).get(), isEmpty);
    // Kategori lama tetap urutan 1; v6 menambah 2 kategori pengeluaran.
    final cats = await newDb.select(newDb.categories).get();
    expect(cats.first.sortOrder, 1);
    expect(cats.skip(1).map((c) => (c.name, c.type)),
        [('Kebutuhan rumah', 0), ('Lainnya', 0)]);
    await newDb.close();
  });

  group('migrasi v2 → v3', () {
    // Isi DB v2: dompet, kategori (id tidak berurutan), transaksi biasa &
    // transfer, budget, tagihan rutin, setoran target.
    final date = DateTime(2026, 11, 3, 12);
    final dateEpoch = date.millisecondsSinceEpoch ~/ 1000;

    Future<void> seedV2(v2.DatabaseAtV2 old) async {
      await old.into(old.wallets).insert(v2.WalletsCompanion.insert(
          id: const Value(1),
          name: 'Cash',
          kind: 0,
          initialBalance: const Value(50000)));
      await old.into(old.wallets).insert(
          v2.WalletsCompanion.insert(id: const Value(2), name: 'BCA', kind: 1));
      for (final id in [3, 7, 12]) {
        await old.into(old.categories).insert(v2.CategoriesCompanion.insert(
            id: Value(id),
            name: 'Kat $id',
            type: 0,
            icon: 'food',
            color: '#FFDCC7'));
      }
      await old.into(old.transactions).insert(v2.TransactionsCompanion.insert(
          id: const Value(10),
          type: 0,
          amount: 25000,
          walletId: 1,
          categoryId: const Value(7),
          note: const Value('bakso'),
          date: dateEpoch,
          source: const Value(1)));
      await old.into(old.transactions).insert(v2.TransactionsCompanion.insert(
          id: const Value(11),
          type: 2,
          amount: 10000,
          walletId: 1,
          toWalletId: const Value(2),
          date: dateEpoch));
      await old.into(old.budgets).insert(v2.BudgetsCompanion.insert(
          categoryId: 7, month: '2026-11', limitAmount: 500000));
      await old.into(old.recurringBills).insert(
          v2.RecurringBillsCompanion.insert(
              name: 'Kos',
              amount: 1200000,
              categoryId: const Value(12),
              walletId: 2,
              dayOfMonth: 5));
      final goalId = await old
          .into(old.goals)
          .insert(v2.GoalsCompanion.insert(name: 'HP', target: 3000000));
      await old.into(old.goalDeposits).insert(v2.GoalDepositsCompanion.insert(
          goalId: goalId, amount: 100000, date: dateEpoch));
    }

    test('skema terbaru valid & index transaksi tetap ada', () async {
      final schema = await verifier.schemaAt(2);
      final old = v2.DatabaseAtV2(schema.newConnection());
      await seedV2(old);
      await old.close();

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      expect(
        await namesOf(db, 'index'),
        containsAll([
          'idx_transactions_date',
          'idx_transactions_wallet_id',
          'idx_transactions_category_id',
          'idx_goal_deposits_goal_id',
          'idx_debt_payments_debt_id',
        ]),
      );
      // Tidak ada sisa tabel sementara dari rebuild.
      expect((await namesOf(db, 'table')).where((n) => n.startsWith('tmp_')),
          isEmpty);
      // FK menyala lagi & tidak ada pelanggaran.
      final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fk.read<int>('foreign_keys'), 1);
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      await db.close();
    });

    test('data lama utuh (transfer, FK) & sortOrder awal = id', () async {
      final schema = await verifier.schemaAt(2);
      final old = v2.DatabaseAtV2(schema.newConnection());
      await seedV2(old);
      await old.close();

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);

      final cats = await db.select(db.categories).get();
      // + kategori pengeluaran bawaan v6 di urutan paling akhir.
      expect(cats.map((c) => (c.id, c.name, c.sortOrder)).toList(), [
        (3, cats[0].name, 3),
        (7, cats[1].name, 7),
        (12, cats[2].name, 12),
        (13, 'Kebutuhan rumah', 13),
        (14, 'Lainnya', 14),
      ]);

      final txs = await (db.select(db.transactions)
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(txs, hasLength(2));
      expect(txs[0].id, 10);
      expect(txs[0].type, TxType.expense);
      expect(txs[0].amount, 25000);
      expect(txs[0].categoryId, 7);
      expect(txs[0].note, 'bakso');
      expect(txs[0].source, TxSource.auto);
      expect(txs[0].date, date);
      expect(txs[1].type, TxType.transfer);
      expect(txs[1].walletId, 1);
      expect(txs[1].toWalletId, 2);
      expect(txs[1].categoryId, isNull);

      expect((await db.select(db.budgets).getSingle()).categoryId, 7);
      expect((await db.select(db.recurringBills).getSingle()).categoryId, 12);
      expect((await db.select(db.goalDeposits).getSingle()).amount, 100000);

      // FK tetap berlaku setelah rebuild.
      await expectLater(
        db.into(db.transactions).insert(TransactionsCompanion.insert(
            type: TxType.expense, amount: 1, walletId: 99, date: date)),
        throwsA(isA<SqliteException>()),
      );
      // Saldo masih benar: 50000 − 25000 − 10000 (Cash), +10000 (BCA).
      final balances = await WalletRepository(db).watchWallets().first;
      expect(balances.map((b) => b.balance), [15000, 10000]);
      await db.close();
    });

    test('baris lama dengan nominal ≤ 0 dibuang saat rebuild', () async {
      final schema = await verifier.schemaAt(2);
      final old = v2.DatabaseAtV2(schema.newConnection());
      await seedV2(old);
      for (final amount in [0, -5000]) {
        await old.into(old.transactions).insert(v2.TransactionsCompanion.insert(
            type: 0, amount: amount, walletId: 1, date: dateEpoch));
      }
      await old.close();

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      final amounts =
          (await db.select(db.transactions).get()).map((t) => t.amount);
      expect(amounts, unorderedEquals([25000, 10000]));
      await db.close();
    });
  });

  group('DB baru (onCreate)', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('onCreate tetap seed dompet & kategori', () async {
      expect(await db.select(db.wallets).get(), hasLength(4));
      // 8 kategori awal + "Kebutuhan rumah" & "Lainnya" pengeluaran (v6).
      expect(await db.select(db.categories).get(), hasLength(10));
    });

    test('seed kategori punya sortOrder berurutan 1..10', () async {
      final cats = await (db.select(db.categories)
            ..orderBy([(c) => OrderingTerm.asc(c.id)]))
          .get();
      expect(cats.map((c) => c.sortOrder), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    });

    test('CHECK(amount > 0): nominal 0 / negatif ditolak DB', () async {
      for (final amount in [0, -1, -25000]) {
        await expectLater(
          db.into(db.transactions).insert(TransactionsCompanion.insert(
              type: TxType.expense,
              amount: amount,
              walletId: 1,
              date: DateTime(2026, 12, 1))),
          throwsA(isA<SqliteException>()),
          reason: 'amount $amount',
        );
      }
      // Update ke 0 juga ditolak.
      final id = await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
              type: TxType.expense,
              amount: 1000,
              walletId: 1,
              date: DateTime(2026, 12, 1)));
      await expectLater(
        db.customStatement(
            'UPDATE transactions SET amount = 0 WHERE id = ?', [id]),
        throwsA(isA<SqliteException>()),
      );
    });

    test('settings: key unik, upsert mengganti value', () async {
      await db
          .into(db.settings)
          .insert(SettingsCompanion.insert(key: 'bioEnabled', value: 'false'));
      await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: 'bioEnabled', value: 'true'));
      final rows = await db.select(db.settings).get();
      expect(rows.single.value, 'true');
    });

    test('recurring_bills: dayOfMonth harus 1–31, active default true',
        () async {
      final id = await db.into(db.recurringBills).insert(
          RecurringBillsCompanion.insert(
              name: 'Kos',
              amount: 1200000,
              walletId: 2,
              dayOfMonth: 5,
              categoryId: const Value(3)));
      final bill = await (db.select(db.recurringBills)
            ..where((b) => b.id.equals(id)))
          .getSingle();
      expect(bill.active, isTrue);
      expect(bill.amount, 1200000);

      expect(
        () => db.into(db.recurringBills).insert(RecurringBillsCompanion.insert(
            name: 'Salah', amount: 1, walletId: 1, dayOfMonth: 32)),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.into(db.recurringBills).insert(RecurringBillsCompanion.insert(
            name: 'Salah', amount: 1, walletId: 1, dayOfMonth: 0)),
        throwsA(isA<SqliteException>()),
      );
    });

    test('goal_deposits & debt_payments ikut terhapus bersama induknya',
        () async {
      final goalId = await db
          .into(db.goals)
          .insert(GoalsCompanion.insert(name: 'HP', target: 3000000));
      await db.into(db.goalDeposits).insert(GoalDepositsCompanion.insert(
          goalId: goalId, amount: 100000, date: DateTime(2026, 12, 1)));
      final debtId = await db.into(db.debts).insert(DebtsCompanion.insert(
          person: 'Ani', direction: DebtDirection.iOwe, amount: 50000));
      await db.into(db.debtPayments).insert(DebtPaymentsCompanion.insert(
          debtId: debtId, amount: 20000, date: DateTime(2026, 12, 2)));

      await (db.delete(db.goals)..where((g) => g.id.equals(goalId))).go();
      await (db.delete(db.debts)..where((d) => d.id.equals(debtId))).go();

      expect(await db.select(db.goalDeposits).get(), isEmpty);
      expect(await db.select(db.debtPayments).get(), isEmpty);
    });

    test('foreign key aktif: setoran ke target yang tidak ada ditolak',
        () async {
      expect(
        () => db.into(db.goalDeposits).insert(GoalDepositsCompanion.insert(
            goalId: 999, amount: 1, date: DateTime(2026, 12, 1))),
        throwsA(isA<SqliteException>()),
      );
    });
  });
}
