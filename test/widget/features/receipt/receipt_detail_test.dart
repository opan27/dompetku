// Layar Detail Struk (T-45c): kertas struk, "Dicatat sebagai" (angka desain
// 14), hapus + Urungkan, Ubah, dan ikon struk di Riwayat.
import 'dart:io';

import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/receipt/receipt_detail_screen.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'receipt_harness.dart';

/// Layar awal yang membuka Detail struk [id] (supaya pop setelah hapus terlihat).
class _Host extends StatelessWidget {
  const _Host(this.id);
  final int id;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReceiptDetailScreen(receiptId: id))),
            child: const Text('Buka detail'),
          ),
        ),
      );
}

Future<void> _open(WidgetTester tester, int id, {required dynamic db, FakePhotoStore? photos}) async {
  await pumpApp(tester, _Host(id),
      db: db, size: const Size(390, 2000), overrides: [receiptPhotoStoreProvider.overrideWithValue(photos ?? FakePhotoStore())]);
  await tester.tap(find.text('Buka detail'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('render: kertas struk + dicatat sebagai (pembagian diskon proporsional desain 14)', (tester) async {
    final db = createTestDb();
    final id = await seedDesignReceipt(db);
    await _open(tester, id, db: db);
    expect(find.text('Detail struk'), findsOneWidget);
    expect(find.text('Minimarket Sejahtera'), findsOneWidget);
    expect(find.text('8 Des 2026 · 14.02 · dibayar BCA'), findsOneWidget);
    expect(find.text('77.800'), findsOneWidget);
    expect(find.text('−2.000'), findsOneWidget);
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.text('75.800'), findsOneWidget);
    expect(find.text('Dicatat sebagai'), findsOneWidget);
    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('−26.696'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('−39.361'), findsOneWidget);
    expect(find.text('Piutang Andi'), findsOneWidget);
    expect(find.text('Teh botol 2×'), findsOneWidget);
    expect(find.text('+9.743'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('receipt-note'))).data,
      'Diskon Rp 2.000 dibagi proporsional ke tiap bagian. Total keluar dari BCA: Rp 75.800.',
    );
    // Tanpa foto → tombol Foto disembunyikan.
    expect(find.byTooltip('Lihat foto struk'), findsNothing);
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Ubah'));
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Hapus struk'));
  });

  testWidgets('foto ada → tombol Foto tampil', (tester) async {
    final dir = Directory.systemTemp.createTempSync('struk');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}${Platform.pathSeparator}1.jpg')..writeAsBytesSync([0]);
    final db = createTestDb();
    final id = await seedDesignReceipt(db, photoPath: file.path);
    await _open(tester, id, db: db);
    // Keberadaan foto dicek async (file sungguhan) di luar build().
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Lihat foto struk'), findsOneWidget);
    expectMinTouch(tester, find.byTooltip('Lihat foto struk'));
  });

  testWidgets('hapus struk → konfirmasi → kembali + Urungkan memulihkan semua', (tester) async {
    final db = createTestDb();
    final id = await seedDesignReceipt(db, photoPath: '/docs/receipts/9.jpg');
    final photos = FakePhotoStore();
    await _open(tester, id, db: db, photos: photos);
    await tester.tap(find.text('Hapus struk'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus struk ini?'), findsOneWidget);
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Buka detail'), findsOneWidget);
    expect(find.text('Struk dihapus.'), findsOneWidget);
    expect(await receiptTxs(db), isEmpty);
    expect(await db.select(db.debts).get(), isEmpty);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(await ReceiptRepository(db).getReceiptDetail(id), isNotNull);
    expect((await receiptTxs(db)).length, 2);
    expect((await db.select(db.debts).get()).single.person, 'Andi');
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(photos.deleted, isEmpty, reason: 'diurungkan → foto tetap');
  });

  testWidgets('hapus tanpa urungkan → foto dihapus setelah snackbar lewat', (tester) async {
    final db = createTestDb();
    final id = await seedDesignReceipt(db, photoPath: '/docs/receipts/9.jpg');
    final photos = FakePhotoStore();
    await _open(tester, id, db: db, photos: photos);
    await tester.tap(find.text('Hapus struk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(photos.deleted, isEmpty, reason: 'masih bisa diurungkan');
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(photos.deleted, ['/docs/receipts/9.jpg']);
  });

  testWidgets('Ubah → Review dengan data tersimpan, simpan ulang mengganti transaksi', (tester) async {
    final db = createTestDb();
    final id = await seedDesignReceipt(db);
    await _open(tester, id, db: db);
    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();
    expect(find.text('Review struk'), findsOneWidget);
    expect(find.text('UBAH STRUK'), findsOneWidget);
    expect(find.text('5 item'), findsOneWidget);
    expect(find.text('Cuma catat total aja'), findsNothing);
    expect(find.text('Cocok dengan total struk'), findsOneWidget);
    // Teh botol kembali untuk Saya → piutang hilang.
    await tester.tap(inItem(2, find.text('untuk Andi')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saya'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Perubahan struk tersimpan!'), findsOneWidget);
    expect(await db.select(db.debts).get(), isEmpty);
    expect((await receiptTxs(db)).fold<int>(0, (a, t) => a + t.amount), 75800);
    expect(find.text('Piutang Andi'), findsNothing);
  });

  testWidgets('Riwayat: transaksi dari struk berikon struk, tap → Detail struk', (tester) async {
    final db = createTestDb();
    await seedDesignReceipt(db);
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.history, db: db);
    await c.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, false);
    await tester.pumpAndSettle();
    // 2 transaksi struk + baris netral piutang struk (v6) "Dipinjamkan ke ...".
    expect(find.byKey(const Key('tx-receipt-icon')), findsNWidgets(3));
    expect(find.byWidgetPredicate((w) => w is TxRow && w.kind == TxRowKind.neutralOut && w.receipt), findsOneWidget);
    final row = find.byWidgetPredicate((w) => w is TxRow && w.receipt).first;
    expect(tester.widget<TxRow>(row).semanticLabel, isNull);
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('ada struk')), findsNWidgets(3));
    handle.dispose();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Detail struk'), findsOneWidget);
    expect(find.text('Dicatat sebagai'), findsOneWidget);
  });
}
