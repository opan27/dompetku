// Layout Review & Detail struk di HP kecil & besar dengan status bar,
// gesture bar, dan teks sistem 1.15: tanpa overflow, Simpan tidak ketutup,
// isi bisa digulir sampai bawah.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/receipt/receipt_review_controller.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'receipt_harness.dart';

const _top = 24.0, _gesture = 48.0, _textScale = 1.15;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = _textScale;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _scrollToEnd(WidgetTester tester, Key listKey) async {
  final list = find.byKey(listKey);
  final scrollable = find.descendant(of: list, matching: find.byType(Scrollable)).first;
  final state = tester.state<ScrollableState>(scrollable);
  // List lazy: batas gulir bisa bertambah setelah anak bawah dibangun.
  for (var i = 0; i < 5; i++) {
    state.position.jumpTo(state.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final label = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$label Review struk: tanpa overflow, Simpan di atas gesture bar', (tester) async {
      _systemBars(tester);
      final p = designReceipt();
      final parsed = ParsedReceipt(
        merchant: 'Toserba Serba Ada Sejahtera Makmur Abadi Cabang Kebon Jeruk',
        purchasedAt: p.purchasedAt,
        hasTime: true,
        paymentMethod: 'SHOPEEPAY',
        items: [
          ...p.items,
          const ParsedItem(name: 'Deterjen cair aroma lavender ukuran keluarga hemat', unitPrice: 1250000, lineTotal: 1250000),
        ],
        discount: p.discount,
        tax: 12000,
        total: 2000000,
      );
      await pumpReview(tester, args: ReviewArgs.scanned(ScannedReceipt(parsed: parsed)), size: size);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(_top));
      final save = tester.getRect(find.widgetWithText(BrutalButton, 'Simpan'));
      expect(save.bottom, lessThanOrEqualTo(size.height - _gesture));
      expect(save.height, greaterThanOrEqualTo(44));
      final list = tester.getRect(find.byKey(const Key('review-list')));
      expect(list.bottom, lessThanOrEqualTo(save.top));
      await _scrollToEnd(tester, const Key('review-list'));
      expect(find.text('Cuma catat total aja'), findsOneWidget);
    });

    testWidgets('$label Detail struk: tanpa overflow, gulir sampai tombol', (tester) async {
      _systemBars(tester);
      final db = createTestDb();
      final id = await seedDesignReceipt(db);
      await pumpRouterApp(tester, initialLocation: AppRoutes.receipt(id), db: db, size: size);
      expect(tester.takeException(), isNull);
      expect(find.text('Detail struk'), findsOneWidget);
      expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(_top));
      final list = tester.getRect(find.byKey(const Key('receipt-detail-list')));
      expect(list.bottom, lessThanOrEqualTo(size.height - _gesture + 0.5));
      await _scrollToEnd(tester, const Key('receipt-detail-list'));
      final del = tester.getRect(find.widgetWithText(BrutalButton, 'Hapus struk'));
      expect(del.bottom, lessThanOrEqualTo(size.height - _gesture));
    });
  }
}
