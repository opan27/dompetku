import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/categories/categories_controller.dart';
import 'package:dompetku/features/categories/categories_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

const _makan = 1, _gaji = 7;

Future<List<Category>> _cats(ProviderContainer c, TxType type) =>
    c.read(categoryRepositoryProvider).getCategories(type: type);

Future<void> _openAdd(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Tambah kategori'));
  await tester.tap(find.text('Tambah kategori'));
  await tester.pumpAndSettle();
}

Future<void> _tapSave(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Simpan'));
  await tester.tap(find.text('Simpan'));
  await tester.pumpAndSettle();
}

void main() {
  group('aturan', () {
    final existing = [
      const Category(id: 1, name: 'Makan', type: TxType.expense, icon: 'food', color: '#FFDCC7', sortOrder: 1),
      const Category(id: 7, name: 'Gaji', type: TxType.income, icon: 'work', color: '#C9F2D0', sortOrder: 1),
    ];

    test('validasi nama: kosong, kepanjangan, dobel per jenis', () {
      expect(validateCategoryName('  ', TxType.expense, existing), isNotNull);
      expect(validateCategoryName('x' * 31, TxType.expense, existing), isNotNull);
      expect(validateCategoryName(' makan ', TxType.expense, existing), isNotNull);
      expect(validateCategoryName('Makan', TxType.income, existing), isNull, reason: 'beda jenis boleh');
      expect(validateCategoryName('Makan', TxType.expense, existing, exceptId: 1), isNull);
      expect(validateCategoryName('Bensin', TxType.expense, existing), isNull);
    });

    test('reorderedIds mengikuti konvensi ReorderableListView', () {
      expect(reorderedIds([1, 2, 3, 4], 0, 2), [2, 1, 3, 4]);
      expect(reorderedIds([1, 2, 3, 4], 3, 0), [4, 1, 2, 3]);
      expect(reorderedIds([1, 2, 3, 4], 1, 4), [1, 3, 4, 2]);
    });
  });

  testWidgets('tab Keluar / Masuk menampilkan kategori sesuai jenis', (tester) async {
    await pumpApp(tester, const CategoriesScreen());
    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('Gaji'), findsNothing);

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Gaji'), findsOneWidget);
    expect(find.text('Makan'), findsNothing);
  });

  testWidgets('tambah kategori: nama, ikon, warna → tersimpan paling akhir', (tester) async {
    final c = await pumpApp(tester, const CategoriesScreen());
    await _openAdd(tester);
    await tester.enterText(find.byType(TextField), 'Bensin');
    await tester.tap(find.byKey(const ValueKey('icon-bike')));
    await tester.ensureVisible(find.bySemanticsLabel('Warna Biru langit'));
    await tester.tap(find.bySemanticsLabel('Warna Biru langit'));
    await _tapSave(tester);

    final list = await _cats(c, TxType.expense);
    final added = list.last;
    expect(added.name, 'Bensin');
    expect(added.icon, 'bike');
    expect(added.color.toUpperCase(), '#CFE6FF');
    expect(find.text('Bensin'), findsOneWidget);
    expect(find.text('Kategori Bensin siap dipakai!'), findsOneWidget);
  });

  testWidgets('nama dobel → pesan error, sheet tetap terbuka', (tester) async {
    final c = await pumpApp(tester, const CategoriesScreen());
    await _openAdd(tester);
    await tester.enterText(find.byType(TextField), 'makan');
    await _tapSave(tester);
    expect(find.text('Udah ada kategori keluar dengan nama ini.'), findsOneWidget);
    expect(find.text('Tambah kategori'), findsWidgets);
    expect(await _cats(c, TxType.expense), hasLength(6));
  });

  testWidgets('ubah nama kategori lewat tap baris', (tester) async {
    final c = await pumpApp(tester, const CategoriesScreen());
    await tester.tap(find.bySemanticsLabel('Ubah kategori Makan'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah kategori'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Makan & minum');
    await _tapSave(tester);
    expect((await c.read(categoryRepositoryProvider).getById(_makan))!.name, 'Makan & minum');
  });

  testWidgets('hapus kategori yang belum dipakai (konfirmasi)', (tester) async {
    final c = await pumpApp(tester, const CategoriesScreen());
    await tester.tap(find.bySemanticsLabel('Ubah kategori Belanja'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hapus kategori'));
    await tester.tap(find.text('Hapus kategori'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect((await _cats(c, TxType.expense)).map((x) => x.name), isNot(contains('Belanja')));
    expect(find.text('Kategori Belanja dihapus.'), findsOneWidget);
  });

  testWidgets('kategori yang dipakai transaksi tidak bisa dihapus', (tester) async {
    final db = createTestDb();
    await TransactionRepository(db).add(type: TxType.income, amount: 1000, walletId: 1, categoryId: _gaji);
    final c = await pumpApp(tester, const CategoriesScreen(), db: db);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ubah kategori Gaji'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hapus kategori'));
    await tester.tap(find.text('Hapus kategori'));
    await tester.pumpAndSettle();
    expect(find.textContaining('masih dipakai transaksi'), findsOneWidget);
    expect(await c.read(categoryRepositoryProvider).getById(_gaji), isNotNull);
  });

  testWidgets('tahan & geser pegangan → urutan tersimpan', (tester) async {
    final c = await pumpApp(tester, const CategoriesScreen());
    final grip = find.byTooltip('Tahan & geser untuk ubah urutan Makan');
    final g = await tester.startGesture(tester.getCenter(grip));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 15));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    final names = (await _cats(c, TxType.expense)).map((x) => x.name).toList();
    expect(names.first, 'Transport');
    expect(names.indexOf('Makan'), greaterThan(0));
  });

  testWidgets('tanpa overflow, target sentuh ≥ 44, tanpa tombol bersarang di 320×640', (tester) async {
    await pumpApp(tester, const CategoriesScreen(), size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    expectMinTouch(tester, find.byTooltip('Tahan & geser untuk ubah urutan Makan'));
    expectNoNestedButtons(tester);
  });
}
