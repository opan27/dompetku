// QA T-45 untuk Review Struk: pembulatan harga satuan tanpa double (Q45-2),
// blokir keluar selama menyimpan + konfirmasi buang (Q45-3), dompet asal
// Catat (Q45-5), sakelar PPN (Q45-6), dan scan yang selesai setelah Catat
// ditutup (Q45-4a).
import 'dart:async';

import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/receipt/receipt_flow.dart';
import 'package:dompetku/features/receipt/receipt_review_controller.dart';
import 'package:dompetku/features/receipt/widgets/review_item_fields.dart';
import 'package:dompetku/services/ocr/fake_receipt_scanner.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../add/add_harness.dart';
import 'receipt_harness.dart';

const _photo = '/docs/receipts/1.jpg';

ReviewArgs _args({ParsedReceipt? parsed, int? defaultWalletId}) =>
    ReviewArgs.scanned(ScannedReceipt(parsed: parsed ?? designReceipt(), photoPath: _photo),
        defaultWalletId: defaultWalletId);

/// Repository yang menahan simpan sampai [gate] selesai.
class _SlowRepo extends ReceiptRepository {
  _SlowRepo(super.db);
  final gate = Completer<void>();

  @override
  Future<int> saveReceipt(ReceiptDraft d, {int? replaceReceiptId}) async {
    await gate.future;
    return super.saveReceipt(d, replaceReceiptId: replaceReceiptId);
  }
}

/// Scanner yang baru selesai setelah [gate] dibuka.
class _SlowScanner extends FakeReceiptScanner {
  _SlowScanner(ScannedReceipt result) : super(smartResult: result);
  final gate = Completer<void>();

  @override
  Future<ScannedReceipt?> scanSmart(ImageSource source) async {
    await gate.future;
    return smartResult;
  }
}

Finder _amountField(int i) =>
    find.descendant(of: inItem(i, find.byType(ReviewAmountField)), matching: find.byType(TextField));

void main() {
  testWidgets('ubah harga item qty 3 → harga satuan dibulatkan ke terdekat (tanpa double)', (tester) async {
    await pumpReview(tester, args: _args());
    expect(inItem(0, find.text('3 × 3.500')), findsOneWidget);
    await tester.enterText(_amountField(0), '10001');
    await tester.pumpAndSettle();
    expect(inItem(0, find.text('3 × 3.334')), findsOneWidget);
  });

  testWidgets('ada perubahan → kembali minta konfirmasi "Buang hasil scan?"', (tester) async {
    final photos = FakePhotoStore();
    final results = <ReviewResult?>[];
    await pumpReview(tester, args: _args(), photos: photos, results: results);
    await tester.tap(checkbox('Roti tawar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Buang hasil scan?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Review struk'), findsOneWidget);
    expect(results, isEmpty);
    expect(photos.deleted, isEmpty);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, buang'));
    await tester.pumpAndSettle();
    expect(find.text('Review struk'), findsNothing);
    expect(results.single, isNull);
    expect(photos.deleted, [_photo]);
  });

  testWidgets('selama menyimpan tombol kembali diblokir, foto tidak dihapus', (tester) async {
    final db = createTestDb();
    final repo = _SlowRepo(db);
    final photos = FakePhotoStore();
    final results = <ReviewResult?>[];
    final c = await pumpApp(
      tester,
      ReviewHost(args: _args(), results: results),
      db: db,
      size: const Size(390, 2600),
      overrides: [
        receiptPhotoStoreProvider.overrideWithValue(photos),
        receiptRepositoryProvider.overrideWithValue(repo),
      ],
    );
    await tester.tap(find.text('Buka review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pakai total struk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    expect(c.read(receiptReviewControllerProvider(_lastArgs(tester))).valueOrNull?.saving, isTrue);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Review struk'), findsOneWidget, reason: 'tidak bisa keluar selagi menyimpan');
    expect(find.text('Buang hasil scan?'), findsNothing);
    expect(photos.deleted, isEmpty);

    repo.gate.complete();
    await tester.pumpAndSettle();
    expect(results.single, isA<ReviewSaved>());
    expect(photos.deleted, isEmpty, reason: 'foto dipakai struk tersimpan');
  });

  testWidgets('metode bayar tak cocok → dompet asal Catat dipakai', (tester) async {
    const parsed = ParsedReceipt(
      merchant: 'Warung',
      paymentMethod: 'QRIS',
      items: [ParsedItem(name: 'Kopi', unitPrice: 5000, lineTotal: 5000)],
      total: 5000,
      rawText: 'WARUNG',
    );
    await pumpReview(tester, args: _args(parsed: parsed, defaultWalletId: bcaId));
    expect(find.descendant(of: find.widgetWithText(BrutalMenuRow, 'Bayar pakai'), matching: find.text('BCA')),
        findsOneWidget);
  });

  testWidgets('sheet info: matikan "PPN sudah termasuk" → isian pajak muncul, pilihan selisih reset', (tester) async {
    await pumpReview(tester, args: _args());
    await tester.tap(find.text('Pakai total struk'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diff-banner-mint')), findsOneWidget);

    await tester.tap(find.byTooltip('Ubah toko dan tanggal'));
    await tester.pumpAndSettle();
    expect(find.text('Pajak & service'), findsNothing);
    final toggle = find.byKey(const Key('review-tax-included'));
    expect(tester.widget<BrutalToggle>(toggle).value, isTrue);
    expectMinTouch(tester, toggle);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final taxField = find.descendant(
        of: find.widgetWithText(BrutalTextField, 'Pajak & service'), matching: find.byType(TextField));
    expect(taxField, findsOneWidget);
    await tester.enterText(taxField, '1000');
    await tester.ensureVisible(find.text('Pakai'));
    await tester.tap(find.text('Pakai'));
    await tester.pumpAndSettle();

    // 74.800 − 2.000 + 1.000 = 73.800 → selisih 2.000, harus dipilih lagi.
    expect(find.byKey(const Key('diff-banner-peach')), findsOneWidget);
    expect(find.text('Selisih Rp 2.000 dengan total struk'), findsOneWidget);
    expect(reviewSaveEnabled(tester), isFalse);
  });

  testWidgets('scan selesai setelah Catat ditutup → foto hasil scan dihapus', (tester) async {
    final photos = FakePhotoStore();
    final scanner = _SlowScanner(ScannedReceipt(parsed: designReceipt(), photoPath: '/r/9.jpg'));
    await pumpViaHost(tester, size: const Size(390, 2600), overrides: [
      receiptScannerProvider.overrideWithValue(scanner),
      receiptPhotoStoreProvider.overrideWithValue(photos),
    ]);
    await tester.tap(find.byTooltip('Scan struk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galeri'));
    await tester.pump();
    // Catat ditutup sebelum scan selesai.
    Navigator.of(tester.element(find.byTooltip('Scan struk'))).pop();
    await tester.pumpAndSettle();
    scanner.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Review struk'), findsNothing);
    expect(photos.deleted, ['/r/9.jpg']);
  });
}

/// Argumen Review yang sedang tampil.
ReviewArgs _lastArgs(WidgetTester tester) =>
    tester.widget<ReviewHost>(find.byType(ReviewHost, skipOffstage: false)).args;
