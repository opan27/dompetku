// Logika Kelola kategori (PRD §6.11): tab jenis, validasi & simpan form,
// urutkan (dipakai baris kategori di Catat), hapus (hanya yang belum dipakai).
// Widget Kategori hanya membaca provider di file ini & provider data-layer.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';

/// Panjang nama maksimum (kolom `categories.name`).
const categoryNameMaxLength = 30;

/// Label jenis kategori (tab & pilihan jenis di form).
String categoryTypeLabel(TxType type) => type == TxType.income ? 'Masuk' : 'Keluar';

/// Tab yang sedang dibuka: pengeluaran / pemasukan.
final categoriesTabProvider = StateProvider.autoDispose<TxType>((ref) => TxType.expense);

/// Isian form tambah/ubah kategori. [id] null = kategori baru.
class CategoryDraft {
  const CategoryDraft({this.id, required this.name, required this.type, required this.icon, required this.color});

  final int? id;
  final String name;
  final TxType type;

  /// Nama ikon di DB, mis. 'food'.
  final String icon;

  /// Hex "#RRGGBB".
  final String color;
}

/// Pesan error nama, atau null kalau valid. Unik per jenis, tanpa beda huruf besar/kecil.
String? validateCategoryName(String name, TxType type, Iterable<Category> existing, {int? exceptId}) {
  final n = name.trim().toLowerCase();
  if (n.isEmpty) return 'Nama kategori belum diisi.';
  if (n.length > categoryNameMaxLength) return 'Nama kepanjangan, maksimal $categoryNameMaxLength huruf.';
  final taken = existing.any((c) => c.id != exceptId && c.type == type && c.name.trim().toLowerCase() == n);
  return taken ? 'Udah ada kategori ${categoryTypeLabel(type).toLowerCase()} dengan nama ini.' : null;
}

/// Urutan id setelah item di [oldIndex] dipindah ke [newIndex]
/// (konvensi [ReorderableListView]: [newIndex] dihitung sebelum item dicabut).
List<int> reorderedIds(List<int> ids, int oldIndex, int newIndex) {
  final list = [...ids];
  final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
  final moved = list.removeAt(oldIndex);
  list.insert(target, moved);
  return list;
}

final categoriesControllerProvider = Provider((ref) => CategoriesController(ref));

class CategoriesController {
  CategoriesController(this._ref);
  final Ref _ref;

  CategoryRepository get _repo => _ref.read(categoryRepositoryProvider);

  /// Simpan form. Mengembalikan pesan error (Bahasa Indonesia) atau null kalau berhasil.
  Future<String?> save(CategoryDraft d) async {
    final all = await _repo.getCategories();
    final error = validateCategoryName(d.name, d.type, all, exceptId: d.id);
    if (error != null) return error;
    try {
      if (d.id == null) {
        await _repo.add(name: d.name, type: d.type, icon: d.icon, color: d.color);
        // Pindah ke tab jenis kategori baru supaya langsung kelihatan.
        _ref.read(categoriesTabProvider.notifier).state = d.type;
      } else {
        final old = await _repo.getById(d.id!);
        if (old == null) return 'Kategorinya udah nggak ada.';
        await _repo.update(old.copyWith(name: d.name, type: d.type, icon: d.icon, color: d.color));
      }
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  /// Simpan urutan baru satu jenis. Error → pesan, sukses → null.
  Future<String?> reorder(List<int> idsInOrder) async {
    try {
      await _repo.reorder(idsInOrder);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  /// Kategori dipakai transaksi → tidak bisa dihapus.
  Future<bool> isInUse(int id) => _repo.isInUse(id);

  /// Hapus. Mengembalikan pesan error, atau null kalau terhapus.
  Future<String?> delete(int id) async {
    try {
      await _repo.delete(id);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }
}
