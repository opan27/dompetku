// Alur scan struk pintar dari Catat (T-45c) memakai FakeReceiptScanner.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/features/add/widgets/scan_flow.dart';
import 'package:dompetku/services/ocr/fake_receipt_scanner.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../add/add_harness.dart';
import 'receipt_harness.dart';

Future<ProviderContainer> _start(WidgetTester tester, FakeReceiptScanner scanner,
    {AppDatabase? db, FakePhotoStore? photos}) async {
  final c = await pumpViaHost(tester, db: db, size: const Size(390, 2600), overrides: [
    receiptScannerProvider.overrideWithValue(scanner),
    receiptPhotoStoreProvider.overrideWithValue(photos ?? FakePhotoStore()),
  ]);
  await tester.tap(find.byTooltip('Scan struk'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Galeri'));
  await tester.pumpAndSettle();
  return c;
}

void main() {
  testWidgets('scan → Review → Simpan: transaksi per kategori, Catat ikut tertutup', (tester) async {
    final db = createTestDb();
    final photos = FakePhotoStore();
    final scanner = FakeReceiptScanner(smartResult: ScannedReceipt(parsed: designReceipt(), photoPath: '/r/1.jpg'));
    await _start(tester, scanner, db: db, photos: photos);
    expect(scanner.sources, [ImageSource.gallery]);
    expect(find.text('Review struk'), findsOneWidget);
    await tester.tap(find.text('Pakai jumlah item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Buka catat'), findsOneWidget, reason: 'Review & Catat tertutup');
    expect(find.text('Struk tersimpan!'), findsOneWidget);
    final txs = await receiptTxs(db);
    expect(txs.fold<int>(0, (a, t) => a + t.amount), 72800);
    expect(photos.deleted, isEmpty);
  });

  testWidgets('struk dari teks (FakeReceiptScanner.fromText) terbaca per item di Review', (tester) async {
    final scanner = FakeReceiptScanner.fromText('TOKO MAJU JAYA\nRoti tawar  16.900\nSusu UHT  7.500\nTOTAL  24.400');
    await _start(tester, scanner);
    expect(find.text('Review struk'), findsOneWidget);
    expect(find.textContaining('item terbaca'), findsOneWidget);
    expect(find.text('2 item terbaca'), findsOneWidget);
  });

  testWidgets('Cuma catat total aja → form Catat terisi total, foto dibuang', (tester) async {
    final photos = FakePhotoStore();
    final scanner = FakeReceiptScanner(smartResult: ScannedReceipt(parsed: designReceipt(), photoPath: '/r/2.jpg'));
    await _start(tester, scanner, photos: photos);
    await tester.tap(find.text('Cuma catat total aja'));
    await tester.pumpAndSettle();
    expect(find.text('Rp 75.800'), findsOneWidget);
    expect(find.byTooltip('Catatan: Minimarket Sejahtera'), findsOneWidget);
    expect(photos.deleted, ['/r/2.jpg']);
  });

  testWidgets('OCR gagal → pesan santai, tetap di Catat', (tester) async {
    final scanner = FakeReceiptScanner(error: Exception('ML Kit error'));
    await _start(tester, scanner);
    expect(find.text(scanErrorMessage), findsOneWidget);
    expect(find.text('Review struk'), findsNothing);
    expect(find.byTooltip('Scan struk'), findsOneWidget);
  });
}
