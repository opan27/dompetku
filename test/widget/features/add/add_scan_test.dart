// Scan struk di Catat (T-32) + isian awal "Bayar tagihan" paylater (T-38).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/add/widgets/scan_flow.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'add_harness.dart';

/// Scanner palsu: kembalikan [result] (atau lempar kalau [fail]).
class FakeScanner implements ReceiptScanner {
  FakeScanner(this.result, {this.fail = false});
  final ReceiptScanResult? result;
  final bool fail;
  final sources = <ImageSource>[];

  @override
  bool get isSupported => true;

  @override
  Future<ReceiptScanResult?> scan(ImageSource source) async {
    sources.add(source);
    if (fail) throw Exception('kamera rusak');
    return result;
  }
}

Future<void> _scanFrom(WidgetTester tester, String source) async {
  await tester.tap(find.byTooltip('Scan struk'));
  await tester.pumpAndSettle();
  expect(find.text('Scan struk dari mana?'), findsOneWidget);
  await tester.tap(find.text(source));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('scanner tidak didukung → tombol scan disembunyikan', (tester) async {
    await pumpApp(tester, const AddScreen());
    expect(find.byTooltip('Scan struk'), findsNothing);
  });

  testWidgets('scan berhasil: nominal & catatan terisi, tersimpan bersumber OCR', (tester) async {
    final scanner = FakeScanner(const ReceiptScanResult(total: 45500, merchant: 'Indomaret', rawText: ''));
    final c = await pumpViaHost(tester, overrides: [receiptScannerProvider.overrideWithValue(scanner)]);
    expectMinTouch(tester, find.byTooltip('Scan struk'));
    await _scanFrom(tester, 'Kamera');
    expect(scanner.sources, [ImageSource.camera]);
    expect(find.text('Rp 45.500'), findsOneWidget);
    expect(find.byTooltip('Catatan: Indomaret'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing, reason: 'tidak menutupi Simpan');
    await tester.tap(find.text('Makan'));
    await tapSave(tester);
    final tx = (await allTx(c)).single;
    expect(tx.amount, 45500);
    expect(tx.note, 'Indomaret');
    expect(tx.source, TxSource.ocr);
    expect(tx.type, TxType.expense);
  });

  testWidgets('total tidak terbaca → snackbar ketik manual, nominal tetap', (tester) async {
    final scanner = FakeScanner(const ReceiptScanResult(rawText: 'buram'));
    await pumpApp(tester, const AddScreen(), overrides: [receiptScannerProvider.overrideWithValue(scanner)]);
    await _scanFrom(tester, 'Galeri');
    expect(scanner.sources, [ImageSource.gallery]);
    expect(find.text(scanNoTotalMessage), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
  });

  testWidgets('batal memotret → diam saja; error → snackbar gagal', (tester) async {
    await pumpApp(tester, const AddScreen(), overrides: [receiptScannerProvider.overrideWithValue(FakeScanner(null))]);
    await _scanFrom(tester, 'Kamera');
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Rp 0'), findsOneWidget);
  });

  testWidgets('scanner melempar error → snackbar gagal', (tester) async {
    await pumpApp(tester, const AddScreen(),
        overrides: [receiptScannerProvider.overrideWithValue(FakeScanner(null, fail: true))]);
    await _scanFrom(tester, 'Kamera');
    expect(find.text(scanErrorMessage), findsOneWidget);
  });

  testWidgets('scan dari tab Transfer pindah ke Keluar', (tester) async {
    final scanner = FakeScanner(const ReceiptScanResult(total: 12000, rawText: ''));
    await pumpApp(tester, const AddScreen(initialType: TxType.transfer),
        overrides: [receiptScannerProvider.overrideWithValue(scanner)]);
    expect(find.byKey(const Key('add-to-wallets')), findsOneWidget);
    await _scanFrom(tester, 'Kamera');
    expect(find.byKey(const Key('add-to-wallets')), findsNothing);
    expect(find.text('Rp 12.000'), findsOneWidget);
  });

  testWidgets('autoScan (/add?scan=1) langsung membuka pilihan sumber', (tester) async {
    final scanner = FakeScanner(const ReceiptScanResult(total: 8000, rawText: ''));
    await pumpApp(tester, const AddScreen(autoScan: true),
        overrides: [receiptScannerProvider.overrideWithValue(scanner)]);
    expect(find.text('Scan struk dari mana?'), findsOneWidget);
  });

  testWidgets('Bayar tagihan: transfer ke dompet paylater, asal dompet non-paylater', (tester) async {
    final db = createTestDb();
    final repo = WalletRepository(db);
    final spay = await repo.add(name: 'SPayLater', kind: WalletKind.paylater, initialBalance: -200000);
    final c = await pumpApp(tester, AddScreen(initialType: TxType.transfer, toWalletId: spay), db: db);
    final to = tester.widget<BrutalChip>(
        find.descendant(of: find.byKey(const Key('add-to-wallets')), matching: find.widgetWithText(BrutalChip, 'SPayLater')));
    expect(to.selected, isTrue);
    final from = tester.widget<BrutalChip>(
        find.descendant(of: find.byKey(const Key('add-from-wallets')), matching: find.widgetWithText(BrutalChip, 'Cash')));
    expect(from.selected, isTrue);
    await typeAmount(tester, ['5', '0', '000']);
    await tapSave(tester);
    final tx = (await allTx(c)).single;
    expect(tx.type, TxType.transfer);
    expect(tx.walletId, cash);
    expect(tx.toWalletId, spay);
  });
}
