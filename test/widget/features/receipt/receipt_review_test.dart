// Layar Review Struk (T-45c): render, centang, selisih, item baru, kategori,
// split orang, simpan.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/receipt/receipt_flow.dart';
import 'package:dompetku/features/receipt/receipt_review_controller.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'receipt_harness.dart';

ReviewArgs _args({ParsedReceipt? parsed, String? photo = '/docs/receipts/1.jpg'}) =>
    ReviewArgs.scanned(ScannedReceipt(parsed: parsed ?? designReceipt(), photoPath: photo));

void main() {
  testWidgets('render dari ParsedReceipt: info toko, item, badge CEK, dompet BCA', (tester) async {
    await pumpReview(tester, args: _args());
    expect(find.text('Review struk'), findsOneWidget);
    expect(find.text('HASIL SCAN'), findsOneWidget);
    expect(find.text('Minimarket Sejahtera'), findsOneWidget);
    expect(find.text('8 Des 2026 · 14.02 · BCA'), findsOneWidget);
    expect(find.text('5 item terbaca'), findsOneWidget);
    expect(find.text('Mi goreng'), findsOneWidget);
    expect(find.text('3 × 3.500'), findsOneWidget);
    // Hanya Tisu wajah yang ragu.
    expect(find.text('CEK'), findsOneWidget);
    expect(inItem(4, find.text('CEK')), findsOneWidget);
    expect(find.text('PPN (sudah termasuk)'), findsOneWidget);
    expect(find.text('−Rp 2.000'), findsOneWidget);
    expect(recordedTotal(tester), 'Rp 72.800');
    // Dompet bawaan dari metode bayar.
    expect(find.text('BCA'), findsWidgets);
    expect(find.text('Bayar pakai'), findsOneWidget);
  });

  testWidgets('centang item mengubah total dicatat', (tester) async {
    await pumpReview(tester, args: _args());
    expect(recordedTotal(tester), 'Rp 72.800');
    await tester.tap(checkbox('Tisu wajah'));
    await tester.pumpAndSettle();
    expect(recordedTotal(tester), 'Rp 59.900');
    expect(checkbox('Tisu wajah', on: false), findsOneWidget);
    await tester.tap(checkbox('Tisu wajah', on: false));
    await tester.pumpAndSettle();
    expect(recordedTotal(tester), 'Rp 72.800');
  });

  testWidgets('selisih: Simpan diblokir → pilih total struk → mint & Simpan aktif; ubah item → reset', (tester) async {
    await pumpReview(tester, args: _args());
    expect(find.byKey(const Key('diff-banner-peach')), findsOneWidget);
    expect(find.text('Selisih Rp 3.000 dengan total struk'), findsOneWidget);
    expect(reviewSaveEnabled(tester), isFalse);
    expect(find.text('Pilih dulu: pakai total struk atau jumlah item.'), findsOneWidget);

    await tester.tap(find.text('Pakai total struk'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diff-banner-mint')), findsOneWidget);
    expect(find.text('Pakai total struk Rp 75.800'), findsOneWidget);
    expect(find.text('Penyesuaian'), findsOneWidget);
    expect(recordedTotal(tester), 'Rp 75.800');
    expect(reviewSaveEnabled(tester), isTrue);

    // Mengubah item setelah memilih → pilihan di-reset.
    await tester.tap(checkbox('Roti tawar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diff-banner-peach')), findsOneWidget);
    expect(reviewSaveEnabled(tester), isFalse);

    await tester.tap(find.text('Pakai jumlah item'));
    await tester.pumpAndSettle();
    expect(find.text('Pakai jumlah item Rp 55.900'), findsOneWidget);
    expect(recordedTotal(tester), 'Rp 55.900');
    expect(reviewSaveEnabled(tester), isTrue);
  });

  testWidgets('cocok dengan total struk → banner mint tanpa perlu pilih', (tester) async {
    final p = designReceipt();
    final parsed = ParsedReceipt(
        merchant: p.merchant, items: p.items, discount: p.discount, taxIncluded: true, total: 72800, purchasedAt: p.purchasedAt);
    await pumpReview(tester, args: _args(parsed: parsed));
    expect(find.text('Cocok dengan total struk'), findsOneWidget);
    expect(reviewSaveEnabled(tester), isTrue);
  });

  testWidgets('tambah item manual: nama & harga diketik, total ikut', (tester) async {
    await pumpReview(tester, args: _args());
    await tester.tap(find.text('Tambah item'));
    await tester.pumpAndSettle();
    expect(find.text('6 item terbaca'), findsOneWidget);
    final fields = inItem(5, find.byType(TextField));
    await tester.enterText(fields.first, 'Permen');
    await tester.enterText(fields.last, '5000');
    await tester.pumpAndSettle();
    expect(inItem(5, find.text('5.000')), findsOneWidget);
    expect(recordedTotal(tester), 'Rp 77.800');
    expect(find.text('Selisih Rp 2.000 dengan total struk'), findsOneWidget);
  });

  testWidgets('chip kategori: tap = berikutnya, tahan = pilih dari daftar', (tester) async {
    final c = await pumpReview(tester, args: _args());
    final cats = await c.read(categoryRepositoryProvider).getCategories(type: TxType.expense);
    final state = c.read(receiptReviewControllerProvider(_lastArgs(tester))).value!;
    final current = cats.indexWhere((x) => x.id == state.draft.items[0].categoryId);
    final next = cats[(current + 1) % cats.length];
    await tester.tap(inItem(0, find.text(cats[current].name)));
    await tester.pumpAndSettle();
    expect(inItem(0, find.text(next.name)), findsOneWidget);

    await tester.longPress(inItem(0, find.text(next.name)));
    await tester.pumpAndSettle();
    expect(find.text('Kategori item'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Kos')));
    await tester.pumpAndSettle();
    expect(inItem(0, find.text('Kos')), findsOneWidget);
  });

  testWidgets('split orang: pilih nama baru → chip "untuk Andi" + kalimat piutang', (tester) async {
    await pumpReview(tester, args: _args());
    await tester.tap(find.text('Pakai total struk'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Jadi '), findsOneWidget);
    expect(find.textContaining('piutang'), findsNothing);

    await tester.tap(inItem(2, find.text('untuk Saya')));
    await tester.pumpAndSettle();
    expect(find.text('Item ini buat siapa?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Andi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pakai nama ini'));
    await tester.pumpAndSettle();
    expect(inItem(2, find.text('untuk Andi')), findsOneWidget);
    final sentence = tester.widget<Text>(find.byKey(const Key('review-sentence'))).data!;
    expect(sentence, matches(RegExp(r'^Jadi \d transaksi per kategori \+ piutang Andi Rp [\d.]+$')));
    // Pilihan selisih tidak hilang (nominal tidak berubah).
    expect(reviewSaveEnabled(tester), isTrue);
  });

  testWidgets('Simpan: lewat repository, transaksi per kategori + piutang, kembali dengan snackbar', (tester) async {
    final db = createTestDb();
    final results = <ReviewResult?>[];
    final photos = FakePhotoStore();
    await pumpReview(tester, args: _args(), db: db, results: results, photos: photos);
    await tester.tap(inItem(2, find.text('untuk Saya')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Andi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pakai nama ini'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pakai total struk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Buka review'), findsOneWidget);
    expect(find.text('Struk tersimpan!'), findsOneWidget);
    expect(results.single, isA<ReviewSaved>());
    final txs = await receiptTxs(db);
    final debts = await db.select(db.debts).get();
    expect(txs, isNotEmpty);
    expect(txs.every((t) => t.source == TxSource.ocr && t.walletId == bcaId), isTrue);
    expect(debts.single.person, 'Andi');
    final sum = txs.fold<int>(0, (a, t) => a + t.amount) + debts.single.amount;
    expect(sum, 75800);
    final receipt = await db.select(db.receipts).getSingle();
    expect(receipt.photoPath, '/docs/receipts/1.jpg');
    expect(photos.deleted, isEmpty, reason: 'foto struk tersimpan tidak dihapus');
  });

  testWidgets('keluar tanpa simpan → foto hasil scan dihapus', (tester) async {
    final photos = FakePhotoStore();
    final results = <ReviewResult?>[];
    await pumpReview(tester, args: _args(), photos: photos, results: results);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(results.single, isNull);
    expect(photos.deleted, ['/docs/receipts/1.jpg']);
  });

  testWidgets('struk tanpa teks → Review kosong + bisa cuma catat total', (tester) async {
    final results = <ReviewResult?>[];
    await pumpReview(tester, args: _args(parsed: ParsedReceipt.empty), results: results);
    expect(find.text('0 item terbaca'), findsOneWidget);
    expect(find.textContaining('belum kebaca jelas'), findsOneWidget);
    expect(reviewSaveEnabled(tester), isFalse);
    await tester.tap(find.text('Cuma catat total aja'));
    await tester.pumpAndSettle();
    expect(results.single, isA<ReviewQuick>());
  });
}

/// Argumen Review yang sedang tampil.
ReviewArgs _lastArgs(WidgetTester tester) =>
    tester.widget<ReviewHost>(find.byType(ReviewHost, skipOffstage: false)).args;
