// QA T-45 (Q45-1): transaksi & piutang bagian dari struk tidak bisa diubah /
// dihapus di luar modul struk — Riwayat, Edit transaksi, Utang — dan Detail
// Struk memberi catatan kalau totalnya sudah tidak sinkron.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/features/debts/debts_controller.dart';
import 'package:dompetku/features/debts/debts_screen.dart';
import 'package:dompetku/features/receipt/receipt_detail_screen.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:dompetku/services/whatsapp_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../add/add_harness.dart';
import '../debts/debts_test_utils.dart';
import 'receipt_harness.dart';

final _linkedSnack = find.textContaining('bagian dari struk');

Future<void> _openDetail(WidgetTester tester, AppDatabase db, int id) async {
  await pumpApp(tester, ReceiptDetailScreen(receiptId: id),
      db: db, size: const Size(390, 2000), overrides: [receiptPhotoStoreProvider.overrideWithValue(FakePhotoStore())]);
}

void main() {
  testWidgets('Riwayat: geser transaksi struk → tidak dihapus, snackbar "Buka struk" → Detail struk', (tester) async {
    final db = createTestDb();
    await seedDesignReceipt(db);
    await pumpRouterApp(tester, initialLocation: AppRoutes.history, db: db);
    final row = find.byWidgetPredicate((w) => w is TxRow && w.receipt).first;
    await tester.drag(row, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsNothing, reason: 'tanpa dialog hapus');
    expect(_linkedSnack, findsOneWidget);
    expect(await receiptTxs(db), hasLength(2), reason: 'transaksi struk tetap ada');
    expect(find.byWidgetPredicate((w) => w is TxRow && w.receipt), findsNWidgets(3), reason: 'transaksi struk + piutang struk (v6)');
    await tester.tap(find.text('Buka struk'));
    await tester.pumpAndSettle();
    expect(find.text('Detail struk'), findsOneWidget);
  });

  testWidgets('Edit transaksi struk: Simpan & Hapus diblokir + tawarkan Buka struk', (tester) async {
    final db = createTestDb();
    await seedDesignReceipt(db);
    final tx = (await receiptTxs(db)).first;
    await pumpViaHost(tester, db: db, txId: tx.id);
    await tapSave(tester);
    expect(_linkedSnack, findsOneWidget);
    await tester.tap(find.byTooltip('Hapus transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsNothing);
    expect(_linkedSnack, findsOneWidget);
    final after = await receiptTxs(db);
    expect(after.map((t) => (t.id, t.amount)), contains((tx.id, tx.amount)));
    expect(find.text('Edit transaksi'), findsOneWidget, reason: 'layar tetap terbuka');
    await tester.tap(find.text('Buka struk'));
    await tester.pumpAndSettle();
    expect(find.text('Detail struk'), findsOneWidget);
  });

  testWidgets('Utang: piutang dari struk → tanpa ubah/hapus, ada "Buka struk"', (tester) async {
    final db = createTestDb();
    await seedDesignReceipt(db);
    await pumpApp(tester, const DebtsScreen(),
        db: db, overrides: [whatsAppLauncherProvider.overrideWithValue(FakeWhatsApp())]);
    await tester.tap(find.text('Andi'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('debt-receipt-notice')), findsOneWidget);
    expect(find.textContaining('Piutang ini dari struk'), findsOneWidget);
    expect(find.text('Simpan'), findsNothing);
    expect(find.text('Hapus catatan'), findsNothing);
    expect(find.text('Riwayat cicilan'), findsOneWidget, reason: 'cicilan tetap bisa');
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Buka struk'));
    await tester.tap(find.text('Buka struk'));
    await tester.pumpAndSettle();
    expect(find.text('Detail struk'), findsOneWidget);
    expect(find.text('Piutang Andi'), findsOneWidget);
  });

  testWidgets('Utang: hapus piutang struk lewat controller → pesan, data tetap', (tester) async {
    final db = createTestDb();
    await seedDesignReceipt(db);
    final c = await pumpApp(tester, const SizedBox(), db: db);
    final debt = (await db.select(db.debts).get()).single;
    final error = await c.read(debtsControllerProvider).delete(debt.id);
    expect(error, contains('dari struk'));
    expect(await db.select(db.debts).get(), hasLength(1));
  });

  testWidgets('Detail struk sinkron → tanpa catatan peringatan', (tester) async {
    final db = createTestDb();
    final id = await seedDesignReceipt(db);
    await _openDetail(tester, db, id);
    expect(find.byKey(const Key('receipt-out-of-sync')), findsNothing);
  });

  testWidgets('Detail struk tidak sinkron → catatan kecil dengan total aktual', (tester) async {
    final db = createTestDb();
    final id = await seedDesignReceipt(db);
    // Data lama: transaksi struk sempat diubah di luar modul struk.
    final tx = (await receiptTxs(db)).first;
    await db.customStatement('UPDATE transactions SET amount = amount + 1000 WHERE id = ?', [tx.id]);
    await _openDetail(tester, db, id);
    final note = find.byKey(const Key('receipt-out-of-sync'));
    expect(note, findsOneWidget);
    expect(find.descendant(of: note, matching: find.textContaining('Rp 76.800')), findsOneWidget);
    expect(find.descendant(of: note, matching: find.textContaining('Rp 75.800')), findsOneWidget);
  });
}
