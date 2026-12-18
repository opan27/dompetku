// Migrasi v3 → v4 (M3): dompet paylater (credit_limit, due_day) + tabel
// catat otomatis notifikasi. Data lama utuh, kolom baru null, tabel & index
// baru ada, gagal di tengah → rollback total, aman diulang.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v6.dart' as v6;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  final date = DateTime(2026, 11, 3, 12);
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

  const newTables = ['notif_sources', 'notif_drafts', 'notif_records'];

  /// DB v3: 3 dompet (cash/bank/ewallet), kategori, belanja & transfer,
  /// tagihan rutin.
  Future<InitializedSchema> seededV3() async {
    final schema = await verifier.schemaAt(3);
    final old = v3.DatabaseAtV3(schema.newConnection());
    await old.into(old.wallets).insert(v3.WalletsCompanion.insert(
        id: const Value(1),
        name: 'Cash',
        kind: 0,
        initialBalance: const Value(50000),
        color: const Value('#FFDCC7')));
    await old.into(old.wallets).insert(
        v3.WalletsCompanion.insert(id: const Value(2), name: 'BCA', kind: 1));
    await old.into(old.wallets).insert(v3.WalletsCompanion.insert(
        id: const Value(3), name: 'GoPay', kind: 2, archived: const Value(1)));
    await old.into(old.categories).insert(v3.CategoriesCompanion.insert(
        id: const Value(5),
        name: 'Makan',
        type: 0,
        icon: 'food',
        color: '#FFDCC7',
        sortOrder: const Value(9)));
    await old.into(old.transactions).insert(v3.TransactionsCompanion.insert(
        id: const Value(10),
        type: 0,
        amount: 25000,
        walletId: 1,
        categoryId: const Value(5),
        note: const Value('bakso'),
        date: dateEpoch));
    await old.into(old.transactions).insert(v3.TransactionsCompanion.insert(
        id: const Value(11),
        type: 2,
        amount: 10000,
        walletId: 1,
        toWalletId: const Value(2),
        date: dateEpoch));
    await old.into(old.recurringBills).insert(v3.RecurringBillsCompanion.insert(
        name: 'Kos', amount: 1200000, walletId: 2, dayOfMonth: 5));
    await old.close();
    return schema;
  }

  /// Buka DB (memicu migrasi); mengembalikan error jika migrasi gagal.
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

  void expectStillV3(InitializedSchema schema) {
    expect(userVersion(schema), 3);
    expect(hasColumn(schema, 'wallets', 'credit_limit'), isFalse);
    expect(hasColumn(schema, 'wallets', 'due_day'), isFalse);
    for (final t in newTables) {
      expect(names(schema, 'table'), isNot(contains(t)));
    }
    expect(
        schema.rawDatabase
            .select('SELECT amount FROM transactions ORDER BY id')
            .map((r) => r['amount']),
        [25000, 10000]);
  }

  test('v3 → v4: skema valid, tabel & index baru ada', () async {
    final schema = await seededV3();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    await db.close();

    expect(userVersion(schema), 6);
    expect(names(schema, 'table'), containsAll(newTables));
    expect(
        names(schema, 'index'),
        containsAll(
            ['idx_notif_drafts_status', 'idx_notif_records_posted_at']));
    expect(names(schema, 'table').where((n) => n.startsWith('tmp_')), isEmpty);
  });

  test('v3 → v4: data dompet & transaksi lama utuh, kolom baru null', () async {
    final schema = await seededV3();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);

    final wallets = await (db.select(db.wallets)
          ..orderBy([(w) => OrderingTerm.asc(w.id)]))
        .get();
    expect(wallets.map((w) => (w.id, w.name, w.kind, w.archived)), [
      (1, 'Cash', WalletKind.cash, false),
      (2, 'BCA', WalletKind.bank, false),
      (3, 'GoPay', WalletKind.ewallet, true),
    ]);
    expect(wallets.first.initialBalance, 50000);
    expect(wallets.first.color, '#FFDCC7');
    expect(wallets.every((w) => w.creditLimit == null && w.dueDay == null),
        isTrue);

    final txs = await (db.select(db.transactions)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    expect(txs.map((t) => (t.id, t.type, t.amount, t.walletId, t.toWalletId)), [
      (10, TxType.expense, 25000, 1, null),
      (11, TxType.transfer, 10000, 1, 2),
    ]);
    expect(txs.first.note, 'bakso');
    expect(txs.first.date, date);
    expect((await db.select(db.categories).get()).first.sortOrder, 9);
    expect((await db.select(db.recurringBills).getSingle()).walletId, 2);

    // Saldo tetap: Cash 50000 − 25000 − 10000, BCA +10000.
    final balances = await WalletRepository(db).watchWallets().first;
    expect(balances.map((b) => b.balance), [15000, 10000]);

    // Tabel baru kosong; FK menyala & bersih.
    expect(await db.select(db.notifSources).get(), isEmpty);
    expect(await db.select(db.notifDrafts).get(), isEmpty);
    expect(await db.select(db.notifRecords).get(), isEmpty);
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(fk.read<int>('foreign_keys'), 1);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);

    // Dompet paylater baru bisa dibuat setelah migrasi.
    final pl = await WalletRepository(db).add(
        name: 'SPayLater',
        kind: WalletKind.paylater,
        creditLimit: 1000000,
        dueDay: 25);
    final row = await db.customSelect(
        'SELECT kind, credit_limit, due_day FROM wallets '
        'WHERE id = ?',
        variables: [Variable.withInt(pl)]).getSingle();
    expect(row.read<int>('kind'), 3);
    expect(row.read<int>('credit_limit'), 1000000);
    expect(row.read<int>('due_day'), 25);
    await db.close();

    // Bisa dibaca dengan skema terbaru (v5) hasil generate.
    final newDb = v6.DatabaseAtV6(schema.newConnection());
    expect((await newDb.select(newDb.wallets).get()), hasLength(4));
    await newDb.close();
  });

  test('v1 → v4 sekaligus valid', () async {
    final schema = await verifier.schemaAt(1);
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 6);
    await db.close();
    expect(names(schema, 'table'), containsAll(newTables));
  });

  group('app mati di tengah migrasi v4 (hook melempar)', () {
    for (final step in ['v4:addColumn', 'v4:tables', 'foreign_key_check']) {
      test('gagal setelah "$step" → rollback ke v3, buka ulang berhasil',
          () async {
        final schema = await seededV3();
        final steps = <String>[];
        final crashing = AppDatabase(schema.newConnection())
          ..debugMigrationHook = (s) async {
            steps.add(s);
            if (s == step) throw StateError('simulasi crash di $s');
          };
        expect(await openAndCapture(crashing), isA<StateError>());
        expect(steps, contains(step));
        expectStillV3(schema);

        final db = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(db, 6);
        expect((await db.select(db.wallets).get()), hasLength(3));
        await db.close();
        expect(userVersion(schema), 6);
      });
    }
  });

  test('idempoten: skema sudah v4 tapi user_version 3 → aman diulang',
      () async {
    final schema = await seededV3();
    final first = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(first, 6);
    await first.customStatement(
        "INSERT INTO notif_sources (package_name, app_label, wallet_id, enabled) "
        "VALUES ('com.bca', 'myBCA', 2, 1)");
    await first.close();

    schema.rawDatabase.execute('PRAGMA user_version = 3');
    final again = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(again, 6);
    expect(
        (await again.select(again.notifSources).getSingle()).appLabel, 'myBCA');
    await again.close();
  });

  group('tabel notifikasi (DB baru)', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    NotifDraftsCompanion draft(String key, {int amount = 15000}) =>
        NotifDraftsCompanion.insert(
          packageName: 'com.bca',
          title: 'myBCA',
          body: 'Transfer ke Budi Rp15.000',
          postedAt: date,
          type: TxType.expense,
          amount: amount,
          dedupeKey: key,
        );

    test('draft: default pending, dedupe_key unik, amount > 0', () async {
      final id = await db.into(db.notifDrafts).insert(draft('a'));
      final row = await (db.select(db.notifDrafts)
            ..where((d) => d.id.equals(id)))
          .getSingle();
      expect(row.status, NotifDraftStatus.pending);
      expect(row.walletId, isNull);
      await expectLater(db.into(db.notifDrafts).insert(draft('a')),
          throwsA(isA<SqliteException>()));
      await expectLater(db.into(db.notifDrafts).insert(draft('b', amount: 0)),
          throwsA(isA<SqliteException>()));
      // Hanya expense/income.
      await expectLater(
          db
              .into(db.notifDrafts)
              .insert(draft('c').copyWith(type: const Value(TxType.transfer))),
          throwsA(isA<SqliteException>()));
    });

    test('hapus dompet/kategori/transaksi → referensi jadi null', () async {
      final wallet = await db
          .into(db.wallets)
          .insert(WalletsCompanion.insert(name: 'Tmp', kind: WalletKind.bank));
      final tx = await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
              type: TxType.expense,
              amount: 15000,
              walletId: wallet,
              date: date));
      await db.into(db.notifSources).insert(NotifSourcesCompanion.insert(
          packageName: 'com.bca', appLabel: 'myBCA', walletId: Value(wallet)));
      await db.into(db.notifDrafts).insert(draft('x').copyWith(
          walletId: Value(wallet),
          categoryId: const Value(1),
          txId: Value(tx),
          status: const Value(NotifDraftStatus.saved)));

      await (db.delete(db.transactions)..where((t) => t.id.equals(tx))).go();
      await (db.delete(db.wallets)..where((w) => w.id.equals(wallet))).go();

      final d = await db.select(db.notifDrafts).getSingle();
      expect(d.txId, isNull);
      expect(d.walletId, isNull);
      expect(d.categoryId, 1);
      final s = await db.select(db.notifSources).getSingle();
      expect(s.walletId, isNull);
      expect(s.enabled, isTrue);
    });

    test('resetAllData ikut mengosongkan tabel notifikasi', () async {
      await db.into(db.notifSources).insert(NotifSourcesCompanion.insert(
          packageName: 'com.bca', appLabel: 'myBCA', walletId: const Value(2)));
      await db.into(db.notifDrafts).insert(draft('r')
          .copyWith(walletId: const Value(2), categoryId: const Value(1)));
      await db.into(db.notifRecords).insert(NotifRecordsCompanion.insert(
          packageName: 'com.bca', title: 't', body: 'b', postedAt: date));

      await db.resetAllData();
      expect(await db.select(db.notifSources).get(), isEmpty);
      expect(await db.select(db.notifDrafts).get(), isEmpty);
      expect(await db.select(db.notifRecords).get(), isEmpty);
      expect(await db.select(db.wallets).get(), hasLength(4));
    });
  });
}
