import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';

/// Kategori pengeluaran/pemasukan.
class CategoryRepository {
  CategoryRepository(this._db);
  final AppDatabase _db;

  SimpleSelectStatement<$CategoriesTable, Category> _select(TxType? type) {
    final q = _db.select(_db.categories)
      ..orderBy([
        (c) => OrderingTerm.asc(c.sortOrder),
        (c) => OrderingTerm.asc(c.id),
      ]);
    if (type != null) q.where((c) => c.type.equalsValue(type));
    return q;
  }

  /// Semua kategori, atau hanya [type] (expense/income).
  /// Urut `sortOrder` lalu `id`.
  Stream<List<Category>> watchCategories({TxType? type}) =>
      _select(type).watch();

  Future<List<Category>> getCategories({TxType? type}) => _select(type).get();

  Future<Category?> getById(int id) =>
      (_db.select(_db.categories)..where((c) => c.id.equals(id)))
          .getSingleOrNull();

  Stream<Category?> watchById(int id) =>
      (_db.select(_db.categories)..where((c) => c.id.equals(id)))
          .watchSingleOrNull();

  /// Tambah kategori; ditaruh paling akhir (sortOrder = maks + 1).
  Future<int> add({
    required String name,
    required TxType type,
    required String icon,
    required String color,
  }) async {
    _check(name, type);
    return _db.transaction(() async {
      final maxOrder = _db.categories.sortOrder.max();
      final row = await (_db.selectOnly(_db.categories)..addColumns([maxOrder]))
          .getSingle();
      final next = (row.read(maxOrder) ?? 0) + 1;
      return _db.into(_db.categories).insert(CategoriesCompanion.insert(
          name: name.trim(),
          type: type,
          icon: icon,
          color: color,
          sortOrder: Value(next)));
    });
  }

  /// Simpan urutan baru: [idsInOrder] mendapat sortOrder 1, 2, 3, ... sesuai
  /// posisinya (dalam satu transaksi DB). Boleh hanya sebagian kategori
  /// (mis. satu tipe saja); kategori lain tidak diubah. Lempar
  /// [InvalidInputException] jika ada id ganda atau id tidak dikenal.
  Future<void> reorder(List<int> idsInOrder) async {
    if (idsInOrder.toSet().length != idsInOrder.length) {
      throw const InvalidInputException('Urutan kategori dobel.');
    }
    await _db.transaction(() async {
      for (var i = 0; i < idsInOrder.length; i++) {
        final n = await (_db.update(_db.categories)
              ..where((c) => c.id.equals(idsInOrder[i])))
            .write(CategoriesCompanion(sortOrder: Value(i + 1)));
        if (n == 0) {
          throw const InvalidInputException('Kategorinya sudah nggak ada.');
        }
      }
    });
  }

  /// Simpan nama/ikon/warna/tipe/urutan. Tipe kategori yang sudah dipakai
  /// transaksi tidak boleh diganti (transaksinya jadi tidak cocok tipe).
  Future<void> update(Category category) async {
    _check(category.name, category.type);
    await _db.transaction(() async {
      final old = await getById(category.id);
      if (old == null) {
        throw const InvalidInputException('Kategorinya sudah nggak ada.');
      }
      if (old.type != category.type && await isInUse(category.id)) {
        throw const InvalidInputException(
            'Kategori ini sudah dipakai transaksi, jadi jenisnya nggak bisa diganti.');
      }
      await _db
          .update(_db.categories)
          .replace(category.copyWith(name: category.name.trim()));
    });
  }

  /// True jika kategori dipakai transaksi.
  Future<bool> isInUse(int id) async {
    final row = await (_db.selectOnly(_db.transactions)
          ..addColumns([_db.transactions.id])
          ..where(_db.transactions.categoryId.equals(id))
          ..limit(1))
        .getSingleOrNull();
    return row != null;
  }

  /// Hapus kategori beserta budget-nya. Tagihan rutin yang memakainya jadi
  /// tanpa kategori (FK set null). Lempar [CategoryInUseException] jika
  /// masih dipakai transaksi.
  Future<void> delete(int id) => _db.transaction(() async {
        if (await isInUse(id)) throw const CategoryInUseException();
        await (_db.delete(_db.budgets)..where((b) => b.categoryId.equals(id)))
            .go();
        await (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
      });

  void _check(String name, TxType type) {
    if (name.trim().isEmpty) {
      throw const InvalidInputException('Nama kategori belum diisi.');
    }
    if (type == TxType.transfer) {
      throw const InvalidInputException(
          'Kategori cuma untuk pengeluaran atau pemasukan.');
    }
  }
}
