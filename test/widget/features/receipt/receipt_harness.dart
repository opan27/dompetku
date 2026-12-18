// Helper bersama test Scan struk pintar (T-45c).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/receipt/receipt_flow.dart';
import 'package:dompetku/features/receipt/receipt_review_controller.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

// ID seed default: dompet Cash 1, BCA 2; kategori pengeluaran Makan 1 … Belanja 6.
const bcaId = 2, makanId = 1, belanjaId = 6;

/// Struk contoh desain 13: selisih Rp 3.000 dengan TOTAL (75.800), Tisu wajah ragu (CEK).
ParsedReceipt designReceipt() => ParsedReceipt(
      merchant: 'Minimarket Sejahtera',
      purchasedAt: DateTime(2026, 12, 8, 14, 2),
      hasTime: true,
      paymentMethod: 'BCA',
      items: const [
        ParsedItem(name: 'Mi goreng', qty: 3, unitPrice: 3500, lineTotal: 10500),
        ParsedItem(name: 'Roti tawar', unitPrice: 16900, lineTotal: 16900),
        ParsedItem(name: 'Teh botol', qty: 2, unitPrice: 5000, lineTotal: 10000),
        ParsedItem(name: 'Sabun cair 450ml', unitPrice: 24500, lineTotal: 24500),
        ParsedItem(name: 'Tisu wajah', unitPrice: 12900, lineTotal: 12900, confidence: 0.5),
      ],
      discount: 2000,
      taxIncluded: true,
      total: 75800,
      rawText: 'MINIMARKET SEJAHTERA',
    );

/// Foto struk palsu: catat yang dihapus, tanpa file sungguhan.
class FakePhotoStore extends ReceiptPhotoStore {
  final deleted = <String?>[];

  @override
  Future<String> save(String srcPath) async => srcPath;

  @override
  Future<void> delete(String? path) async => deleted.add(path);
}

/// Layar awal dengan tombol yang membuka Review untuk [args]; hasilnya disimpan di [results].
class ReviewHost extends StatelessWidget {
  const ReviewHost({super.key, required this.args, required this.results});

  final ReviewArgs args;
  final List<ReviewResult?> results;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async => results.add(await openReceiptReview(context, args)),
            child: const Text('Buka review'),
          ),
        ),
      );
}

/// Pompa [ReviewHost] lalu buka Review dari [scanned]. Mengembalikan container.
Future<ProviderContainer> pumpReview(
  WidgetTester tester, {
  required ReviewArgs args,
  List<ReviewResult?>? results,
  AppDatabase? db,
  FakePhotoStore? photos,
  Size size = const Size(390, 2600),
}) async {
  final c = await pumpApp(
    tester,
    ReviewHost(args: args, results: results ?? []),
    db: db,
    size: size,
    overrides: [receiptPhotoStoreProvider.overrideWithValue(photos ?? FakePhotoStore())],
  );
  await tester.tap(find.text('Buka review'));
  await tester.pumpAndSettle();
  return c;
}

/// Kartu item ke-[i] (kunci stabil = urutan awal).
Finder itemCard(int i) => find.byKey(ValueKey('review-item-$i'));

/// Teks [text] di dalam kartu item ke-[i].
Finder inItem(int i, Finder f) => find.descendant(of: itemCard(i), matching: f);

/// Kotak centang item bernama [name] (dalam keadaan [on]).
Finder checkbox(String name, {bool on = true}) => find.byWidgetPredicate(
    (w) => w is BrutalPressable && w.semanticLabel == (on ? 'Jangan catat $name' : 'Catat $name'));

/// Total dicatat di kartu ringkasan.
String recordedTotal(WidgetTester tester) {
  final texts = tester.widgetList<Text>(find.descendant(of: find.byKey(const Key('review-total')), matching: find.byType(Text)));
  return texts.last.data!;
}

bool reviewSaveEnabled(WidgetTester tester) =>
    tester.widget<BrutalButton>(find.widgetWithText(BrutalButton, 'Simpan')).onPressed != null;

/// Simpan struk contoh desain 14 (Makan 27.400 / Belanja 40.400 / Andi 10.000, diskon 2.000).
Future<int> seedDesignReceipt(AppDatabase db, {String? photoPath}) => ReceiptRepository(db).saveReceipt(ReceiptDraft(
      merchant: 'Minimarket Sejahtera',
      purchasedAt: DateTime(2026, 12, 8, 14, 2),
      walletId: bcaId,
      paymentMethod: 'BCA',
      items: [
        ReceiptItemDraft(name: 'Mi goreng', qty: 3, unitPrice: 3500, categoryId: makanId),
        ReceiptItemDraft(name: 'Roti tawar', unitPrice: 16900, categoryId: makanId),
        ReceiptItemDraft(name: 'Teh botol', qty: 2, unitPrice: 5000, categoryId: makanId, personName: 'Andi'),
        ReceiptItemDraft(name: 'Sabun cair', unitPrice: 24500, categoryId: belanjaId),
        ReceiptItemDraft(name: 'Tisu wajah', unitPrice: 15900, categoryId: belanjaId),
      ],
      discount: 2000,
      receiptTotal: 75800,
      photoPath: photoPath,
    ));

Future<List<Transaction>> receiptTxs(AppDatabase db) async =>
    (await db.select(db.transactions).get()).where((t) => t.receiptId != null).toList();
