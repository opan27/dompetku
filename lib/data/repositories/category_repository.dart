import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';

/// Kategori pengeluaran/pemasukan.
class CategoryRepository {
  CategoryRepository(this._db);
  final AppDatabase _db;

  SimpleSelectStatement<$CategoriesTable, Category> _select(TxType? type) {
    final q = _db.select(_db.categories)
      ..orderBy([(c) => OrderingTerm.asc(c.id)]);
    if (type != null) q.where((c) => c.type.equalsValue(type));
    return q;
  }

  /// Semua kategori, atau hanya [type] (expense/income).
  Stream<List<Category>> watchCategories({TxType? type}) =>
      _select(type).watch();

  Future<List<Category>> getCategories({TxType? type}) => _select(type).get();

  Future<Category?> getById(int id) =>
      (_db.select(_db.categories)..where((c) => c.id.equals(id)))
          .getSingleOrNull();

  Future<int> add({
    required String name,
    required TxType type,
    required String icon,
    required String color,
  }) async {
    _check(name, type);
    return _db.into(_db.categories).insert(CategoriesCompanion.insert(
        name: name.trim(), type: type, icon: icon, color: color));
  }

  Future<void> update(Category category) async {
    _check(category.name, category.type);
    await _db
        .update(_db.categories)
        .replace(category.copyWith(name: category.name.trim()));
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
