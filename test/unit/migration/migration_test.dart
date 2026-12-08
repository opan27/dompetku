// Test migrasi skema Drift. Skema tiap versi ada di drift_schemas/,
// helper di generated/ dibuat dengan:
//   dart run drift_dev schema generate --data-classes --companions drift_schemas/ test/unit/migration/generated/
import 'package:dompetku/data/database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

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

  test('skema v2 hasil onCreate sama dengan drift_schemas/v2', () async {
    final schema = await verifier.schemaAt(2);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 2);
    await db.close();
  });

  test('upgrade v1 → v2 menghasilkan skema v2 yang valid', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 2);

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

  test('upgrade v1 → v2 menjaga data lama tetap utuh', () async {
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

    // Migrasi ke v2 lewat AppDatabase.
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 2);
    await db.close();

    // Baca ulang dengan skema v2.
    final newDb = v2.DatabaseAtV2(schema.newConnection());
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
    await newDb.close();
  });

  group('tabel v2 di DB baru', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('onCreate tetap seed dompet & kategori', () async {
      expect(await db.select(db.wallets).get(), hasLength(4));
      expect(await db.select(db.categories).get(), hasLength(8));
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
