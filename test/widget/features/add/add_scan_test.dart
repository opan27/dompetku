// Scan struk di Catat (T-32; sejak T-45c lewat Review Struk, mode cepat = "Cuma catat total aja") + isian awal "Bayar tagihan" paylater (T-38).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/add/widgets/scan_flow.dart';
import 'package:dompetku/services/ocr/fake_receipt_scanner.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'add_harness.dart';

/// Scanner pintar palsu yang mengembalikan struk [parsed] (null = batal).
FakeReceiptScanner _scanner(ParsedReceipt? parsed, {bool fail = false}) => FakeReceiptScanner(
      smartResult: parsed == null ? null : ScannedReceipt(parsed: parsed),
      error: fail ? Exception('kamera rusak') : null,
    );

/// Di Review Struk: pilih "Cuma catat total aja" (mode cepat lama).
Future<void> _quick(WidgetTester tester) async {
  expect(find.text('Review struk'), findsOneWidget);
  await tester.tap(find.text('Cuma catat total aja'));
  await tester.pumpAndSettle();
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
    final scanner = _scanner(const ParsedReceipt(total: 45500, merchant: 'Indomaret'));
    final c = await pumpViaHost(tester, overrides: [receiptScannerProvider.overrideWithValue(scanner)]);
    expectMinTouch(tester, find.byTooltip('Scan struk'));
    await _scanFrom(tester, 'Kamera');
    await _quick(tester);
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
    final scanner = _scanner(const ParsedReceipt(rawText: 'buram'));
    await pumpApp(tester, const AddScreen(), overrides: [receiptScannerProvider.overrideWithValue(scanner)]);
    await _scanFrom(tester, 'Galeri');
    await _quick(tester);
    expect(scanner.sources, [ImageSource.gallery]);
    expect(find.text(scanNoTotalMessage), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
  });

  testWidgets('batal memotret → diam saja; error → snackbar gagal', (tester) async {
    await pumpApp(tester, const AddScreen(), overrides: [receiptScannerProvider.overrideWithValue(_scanner(null))]);
    await _scanFrom(tester, 'Kamera');
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Rp 0'), findsOneWidget);
  });

  testWidgets('scanner melempar error → snackbar gagal', (tester) async {
    await pumpApp(tester, const AddScreen(),
        overrides: [receiptScannerProvider.overrideWithValue(_scanner(null, fail: true))]);
    await _scanFrom(tester, 'Kamera');
    expect(find.text(scanErrorMessage), findsOneWidget);
  });

  testWidgets('scan dari tab Transfer pindah ke Keluar', (tester) async {
    final scanner = _scanner(const ParsedReceipt(total: 12000));
    await pumpApp(tester, const AddScreen(initialType: TxType.transfer),
        overrides: [receiptScannerProvider.overrideWithValue(scanner)]);
    expect(find.byKey(const Key('add-to-wallets')), findsOneWidget);
    await _scanFrom(tester, 'Kamera');
    await _quick(tester);
    expect(find.byKey(const Key('add-to-wallets')), findsNothing);
    expect(find.text('Rp 12.000'), findsOneWidget);
  });

  testWidgets('autoScan (/add?scan=1) langsung membuka pilihan sumber', (tester) async {
    final scanner = _scanner(const ParsedReceipt(total: 8000));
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
