// Tersimpan muat satu layar di HP kecil & besar dengan status bar, gesture
// bar, dan teks sistem agak besar: tombol aksi selalu terlihat tanpa scroll.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/saved/saved_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../add/add_harness.dart';

const _top = 24.0, _gesture = 48.0;

/// Transaksi dengan catatan panjang + budget, supaya semua bagian tampil.
Future<(AppDatabase, int)> _seed() async {
  final db = createTestDb();
  await BudgetRepository(db).setLimit(categoryId: makan, month: '2026-12', limitAmount: 30000);
  final id = await TransactionRepository(db).add(
    type: TxType.expense,
    amount: 25000000,
    walletId: gopay,
    categoryId: makan,
    note: 'Makan siang bareng teman kantor di warung padang',
    date: testNow,
  );
  return (db, id);
}

void main() {
  for (final scale in const [1.0, 1.15, 1.6]) {
    for (final size in const [Size(360, 640), Size(412, 915)]) {
      final name = '${size.width.toInt()}×${size.height.toInt()} teks $scale';

      testWidgets('$name: tanpa overflow, tombol terlihat di atas gesture bar', (tester) async {
        tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final (db, id) = await _seed();
        await pumpApp(tester, SavedScreen(txId: id), db: db, size: size);
        expect(tester.takeException(), isNull);

        expect(find.byKey(const Key('saved-budget')), findsOneWidget);
        expect(
          find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down),
          findsNothing,
          reason: 'tanpa scroll vertikal',
        );
        for (final label in ['Catat lagi', 'Ke beranda']) {
          final r = tester.getRect(find.widgetWithText(BrutalButton, label));
          expect(r.bottom + AppShadow.l, lessThanOrEqualTo(size.height - _gesture), reason: label);
          expect(r.height, AppSize.buttonPair);
          // Label satu baris, utuh di dalam tombol (dikecilkan kalau sempit).
          final text = tester.getRect(find.text(label));
          expect(tester.widget<Text>(find.text(label)).maxLines, 1);
          expect(r.contains(text.topLeft) && r.contains(text.bottomRight), isTrue, reason: '$label di dalam tombol');
        }
        // Kartu di atas tombol & di dalam layar (bayangan tidak terpotong).
        final progress = tester.getRect(find.byKey(const Key('saved-progress')));
        final buttons = tester.getRect(find.widgetWithText(BrutalButton, 'Catat lagi'));
        expect(progress.bottom + AppShadow.lPlus, lessThanOrEqualTo(buttons.top));
        expect(progress.right + AppShadow.lPlus, lessThanOrEqualTo(size.width));
        expect(tester.getRect(find.text('Tersimpan!')).top, greaterThanOrEqualTo(_top));
        // Kotak streak tetap kelihatan (tidak terdesak label).
        expect(tester.getSize(find.byKey(const Key('streak-box-0'))).width, greaterThan(6));
      });
    }
  }

  testWidgets('412×915: Dompi tampil ukuran penuh 170', (tester) async {
    final (db, id) = await _seed();
    await pumpApp(tester, SavedScreen(txId: id), db: db, size: const Size(412, 915));
    expect(tester.getSize(find.byType(DompiMascot)).height, AppSize.dompiCelebrate);
  });
}
