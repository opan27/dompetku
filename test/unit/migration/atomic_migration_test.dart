// Migrasi atomik: seluruh upgrade (v1→v2→v3) dalam satu transaksi,
// foreign_key_check sebelum commit, rollback total saat gagal, dan aman
// diulang (idempoten).
import 'package:dompetku/data/database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  final dateEpoch = DateTime(2026, 11, 3, 12).millisecondsSinceEpoch ~/ 1000;

  int userVersion(InitializedSchema s) =>
      s.rawDatabase.select('PRAGMA user_version').first['user_version'] as int;

  bool hasSortOrder(InitializedSchema s) => s.rawDatabase
      .select('PRAGMA table_info(categories)')
      .any((r) => r['name'] == 'sort_order');

  Set<String> tables(InitializedSchema s) => s.rawDatabase
      .select("SELECT name FROM sqlite_master WHERE type = 'table'")
      .map((r) => r['name'] as String)
      .toSet();

  List<int> amounts(InitializedSchema s) => s.rawDatabase
      .select('SELECT amount FROM transactions ORDER BY id')
      .map((r) => r['amount'] as int)
      .toList();

  /// DB v2: 2 dompet, 1 kategori, transaksi valid + 1 baris nominal 0.
  Future<InitializedSchema> seededV2() async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    await old.into(old.wallets).insert(
        v2.WalletsCompanion.insert(id: const Value(1), name: 'Cash', kind: 0));
    await old.into(old.wallets).insert(
        v2.WalletsCompanion.insert(id: const Value(2), name: 'BCA', kind: 1));
    await old.into(old.categories).insert(v2.CategoriesCompanion.insert(
        id: const Value(5),
        name: 'Makan',
        type: 0,
        icon: 'food',
        color: '#FFDCC7'));
    await old.into(old.transactions).insert(v2.TransactionsCompanion.insert(
        type: 0,
        amount: 25000,
        walletId: 1,
        categoryId: const Value(5),
        date: dateEpoch));
    await old.into(old.transactions).insert(v2.TransactionsCompanion.insert(
        type: 0, amount: 0, walletId: 1, date: dateEpoch));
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

  /// Pastikan DB masih persis v2 setelah migrasi gagal.
  void expectStillV2(InitializedSchema schema) {
    expect(userVersion(schema), 2);
    expect(hasSortOrder(schema), isFalse);
    // Baris nominal 0 belum terhapus → DELETE ikut di-rollback.
    expect(amounts(schema), containsAll([25000, 0]));
    expect(tables(schema).where((n) => n.startsWith('tmp_')), isEmpty);
  }

  group('pelanggaran foreign key', () {
    test(
        'migrasi v2→v3 gagal & DB tetap utuh di v2; setelah dibetulkan '
        'migrasi berhasil', () async {
      final schema = await seededV2();
      // Transaksi yatim (dompet 99 tidak ada); FK mati di koneksi v2 mentah.
      schema.rawDatabase.execute(
          'INSERT INTO transactions (type, amount, wallet_id, date, note, '
          "source, created_at) VALUES (0, 7000, 99, $dateEpoch, '', 0, 0)");

      final error = await openAndCapture(AppDatabase(schema.newConnection()));
      expect(error, isNotNull);
      expect(error.toString(), contains('foreign key'));
      expectStillV2(schema);
      expect(amounts(schema), [25000, 0, 7000]);

      // Data dibetulkan → pembukaan berikutnya berhasil migrasi.
      schema.rawDatabase
          .execute('DELETE FROM transactions WHERE wallet_id = 99');
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      expect((await db.select(db.transactions).get()).map((t) => t.amount),
          [25000]);
      final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fk.read<int>('foreign_keys'), 1);
      await db.close();
      expect(userVersion(schema), 6);
    });
  });

  group('app mati di tengah migrasi (hook melempar)', () {
    for (final step in [
      'v3:addColumn',
      'v3:delete',
      'v3:rebuild',
      'foreign_key_check',
    ]) {
      test('gagal setelah "$step" → rollback, buka ulang berhasil', () async {
        final schema = await seededV2();
        final steps = <String>[];
        final crashing = AppDatabase(schema.newConnection())
          ..debugMigrationHook = (s) async {
            steps.add(s);
            if (s == step) throw StateError('simulasi crash di $s');
          };
        final error = await openAndCapture(crashing);
        expect(error, isA<StateError>());
        expect(steps, contains(step));
        expectStillV2(schema);

        // Buka ulang tanpa hook: tidak ada "duplicate column", skema valid.
        final db = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(db, 6);
        // Kategori user (id 5); migrasi v6 menambah kategori bawaan lain.
        final cats = await (db.select(db.categories)
              ..where((c) => c.id.equals(5)))
            .get();
        expect(cats.single.sortOrder, 5);
        expect((await db.select(db.transactions).get()).map((t) => t.amount),
            [25000]);
        await db.close();
      });
    }

    test('v1→v3 gagal di langkah v2 → tabel v2 ikut di-rollback', () async {
      final schema = await verifier.schemaAt(1);
      final old = v1.DatabaseAtV1(schema.newConnection());
      await old
          .into(old.wallets)
          .insert(v1.WalletsCompanion.insert(name: 'Cash', kind: 0));
      await old.close();

      final crashing = AppDatabase(schema.newConnection())
        ..debugMigrationHook = (s) async {
          if (s == 'v2:tables') throw StateError('simulasi crash');
        };
      expect(await openAndCapture(crashing), isA<StateError>());
      expect(userVersion(schema), 1);
      expect(tables(schema), isNot(contains('settings')));
      expect(tables(schema), isNot(contains('goal_deposits')));

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      expect((await db.select(db.wallets).getSingle()).name, 'Cash');
      await db.close();
    });
  });

  group('idempoten', () {
    test(
        'skema sudah v3 tapi user_version masih 2 → migrasi ulang aman & '
        'urutan kategori user tidak direset', () async {
      final schema = await seededV2();
      final first = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(first, 6);
      await first.customStatement('UPDATE categories SET sort_order = 42');
      await first.close();

      // Seolah versi belum tercatat (mis. DB dari build lama yang crash).
      schema.rawDatabase.execute('PRAGMA user_version = 2');

      final again = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(again, 6);
      expect(
          (await (again.select(again.categories)
                    ..where((c) => c.id.equals(5)))
                  .getSingle())
              .sortOrder,
          42);
      expect(
          (await again.select(again.transactions).get()).map((t) => t.amount),
          [25000]);
      await again.close();
    });

    test('skema sudah v2 tapi user_version 1 → index & tabel tidak dobel',
        () async {
      final schema = await verifier.schemaAt(2);
      schema.rawDatabase.execute('PRAGMA user_version = 1');
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 6);
      await db.close();
      expect(userVersion(schema), 6);
    });

    test('user_version di-commit bersama skema (di dalam transaksi)', () async {
      final schema = await seededV2();
      int? versionAtCheck;
      final db = AppDatabase(schema.newConnection())
        ..debugMigrationHook = (s) async {
          if (s == 'v3:rebuild') {
            // Masih di dalam transaksi: versi belum berubah.
            versionAtCheck = userVersion(schema);
          }
        };
      await verifier.migrateAndValidate(db, 6);
      await db.close();
      expect(versionAtCheck, 2);
      expect(userVersion(schema), 6);
    });
  });
}
