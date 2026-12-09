// Layar Catat muat satu layar tanpa scroll (HP kecil s.d. besar, teks sistem
// besar, gesture bar), keypad mengisi sisa tinggi, kategori bisa digeser.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/add/widgets/category_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'add_harness.dart';

Rect _saveRect(WidgetTester tester) => tester.getRect(find.widgetWithText(BrutalButton, 'Simpan'));

/// Tinggi visual satu tombol keypad.
double _keyHeight(WidgetTester tester) => tester.widget<Keypad>(find.byType(Keypad)).keyHeight!;

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name: Simpan terlihat tanpa scroll, semua tipe', (tester) async {
      await pumpApp(tester, const AddScreen(), size: size);
      expect(
          find.byType(Scrollable).evaluate().where((e) {
            final s = e.widget as Scrollable;
            return s.axisDirection == AxisDirection.down || s.axisDirection == AxisDirection.up;
          }),
          isEmpty,
          reason: 'tidak ada scroll vertikal');
      for (final t in ['Keluar', 'Masuk', 'Transfer']) {
        await tester.tap(find.text(t));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: t);
        final save = _saveRect(tester);
        expect(save.top, greaterThanOrEqualTo(0));
        // Bayangan Simpan (4) juga masih di dalam layar.
        expect(save.bottom + AppShadow.l, lessThanOrEqualTo(size.height), reason: t);
        final h = _keyHeight(tester);
        expect(h, inInclusiveRange(AppSize.keyAmountMin, AppSize.keyAmountMax), reason: t);
        // Baris terakhir keypad (+ bayangan) di atas Simpan.
        final lastKey = tester.getRect(find.byTooltip('Hapus'));
        expect(lastKey.bottom + AppShadow.m, lessThanOrEqualTo(save.top), reason: t);
      }
      // Tombol keypad bisa langsung ditekan tanpa scroll.
      await tester.tap(find.descendant(of: find.byType(Keypad), matching: find.text('7')));
      await tester.pump();
      expect(find.text('Rp 7'), findsOneWidget);
    });

    testWidgets('$name: teks sistem besar (1.4) tetap muat tanpa overflow', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, const AddScreen(), size: size);
      expect(tester.takeException(), isNull);
      expect(_saveRect(tester).bottom, lessThanOrEqualTo(size.height));
      final scaler = MediaQuery.textScalerOf(tester.element(find.text('Simpan')));
      expect(scaler.scale(10), closeTo(10 * AppSize.addTextScaleMax, 0.01));
    });
  }

  testWidgets('Simpan & keypad tidak ketutup gesture bar / status bar', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    await pumpApp(tester, const AddScreen(), size: const Size(412, 915));
    expect(tester.takeException(), isNull);
    expect(_saveRect(tester).bottom + AppShadow.l, lessThanOrEqualTo(915 - 48));
    expect(tester.getRect(find.text('Catat transaksi')).top, greaterThanOrEqualTo(24));
  });

  testWidgets('360×640 + status bar & tombol navigasi: mode ringkas, Simpan tetap terlihat', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    addTearDown(tester.view.resetPadding);
    await pumpApp(tester, const AddScreen(), size: const Size(360, 640));
    expect(tester.takeException(), isNull);
    expect(find.text('Catat transaksi'), findsNothing, reason: 'tab naik ke baris header');
    final back = tester.getRect(find.byTooltip('Kembali'));
    final tabs = tester.getRect(find.byType(BrutalTabs<TxType>));
    expect(tabs.center.dy, closeTo(back.center.dy, 1));
    expect(_saveRect(tester).bottom + AppShadow.l, lessThanOrEqualTo(640 - 48));
    expect(_keyHeight(tester), greaterThanOrEqualTo(AppSize.keyAmountMin));
  });

  testWidgets('kategori: 4 tile penuh + sebagian tile ke-5, gradasi hilang di ujung', (tester) async {
    await pumpApp(tester, const AddScreen(), size: const Size(360, 640));
    final tiles = find.byType(CategoryTile);
    final first = tester.getRect(tiles.at(0));
    expect(first.left, AppSpace.screenH, reason: 'sejajar tepi kiri konten');
    expect(first.height, AppSize.categoryTileCompactHeight);
    final w = categoryTileWidthFor(360);
    expect(first.width, w);
    final fifth = tester.getRect(tiles.at(4));
    final peek = 360 - fifth.left;
    expect(peek, closeTo(w / 3, 1), reason: '±1/3 tile ke-5 mengintip');

    double fade() => tester.widget<AnimatedOpacity>(find.byKey(const Key('add-categories-fade'))).opacity;
    expect(fade(), 1, reason: 'masih ada lanjutan');
    await tester.drag(find.byKey(const Key('add-categories')), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(fade(), 0, reason: 'sudah di ujung list');
    // Tile terakhir tidak mepet: ada ruang 24 di kanan.
    expect(tester.getRect(tiles.last).right, lessThanOrEqualTo(360 - AppSpace.screenH + 0.5));
  });

  testWidgets('kategori terpilih otomatis digeser supaya terlihat penuh', (tester) async {
    await pumpApp(tester, const AddScreen(), size: const Size(360, 640));
    final fifth = tester.getRect(find.byType(CategoryTile).at(4));
    expect(fifth.right, greaterThan(360), reason: 'awalnya terpotong');
    await tester.tapAt(Offset(fifth.left + 6, fifth.center.dy)); // ketuk bagian yang mengintip
    await tester.pumpAndSettle();
    final r = tester.getRect(find.byType(CategoryTile).at(4));
    expect(r.right, lessThanOrEqualTo(360 - AppSpace.screenH + 0.5));
    expect(tester.widget<CategoryTile>(find.byType(CategoryTile).at(4)).selected, isTrue);
  });

  testWidgets('catatan lewat bottom sheet, batal tidak mengubah', (tester) async {
    final c = await pumpApp(tester, const AddScreen(), size: const Size(360, 640));
    expect(find.byType(TextField), findsNothing, reason: 'bukan TextField permanen');
    await tester.tap(find.byKey(const Key('add-note')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Kopi');
    await tester.tap(find.text('Simpan catatan'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Catatan: Kopi'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-note')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Batal');
    await tester.tapAt(const Offset(10, 10)); // tutup tanpa simpan
    await tester.pumpAndSettle();
    expect(find.byTooltip('Catatan: Kopi'), findsOneWidget);

    await typeAmount(tester, ['5']);
    await tester.tap(find.text('Makan'));
    await tapSave(tester);
    expect((await allTx(c)).single.note, 'Kopi');
  });
}
