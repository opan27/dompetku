import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/utils/format.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_controller.dart' show undoFailedMessage;
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/history/history_controller.dart';
import 'package:dompetku/features/history/history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../helpers.dart';
import '../add/add_harness.dart';

/// DB uji berisi 4 transaksi: 2 hari ini, 1 kemarin, 1 minggu lalu.
Future<AppDatabase> _seeded() async {
  final db = createTestDb();
  final r = TransactionRepository(db);
  await r.add(
      type: TxType.expense, amount: 25000, walletId: gopay, categoryId: makan,
      note: 'Makan siang', date: DateTime(2026, 12, 8, 12, 10), source: TxSource.auto);
  await r.add(
      type: TxType.expense, amount: 18000, walletId: gopay, categoryId: transport,
      note: 'Ojek online', date: DateTime(2026, 12, 8, 8, 15));
  await r.add(
      type: TxType.income, amount: 5500000, walletId: bca, categoryId: gaji,
      note: 'Gaji Desember', date: DateTime(2026, 12, 7, 9));
  await r.add(
      type: TxType.expense, amount: 42000, walletId: cash, categoryId: makan,
      note: 'Ngopi bareng', date: DateTime(2026, 12, 1, 16, 5));
  return db;
}

Future<ProviderContainer> _pump(WidgetTester tester, {AppDatabase? db, int? walletId, Size size = const Size(390, 844)}) async {
  final c = await pumpApp(tester, HistoryScreen(walletId: walletId), db: db ?? await _seeded(), size: size);
  // Saldo tampil (bawaan setting bisa "sembunyikan" sebelum terbaca).
  await c.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, false);
  await tester.pumpAndSettle();
  return c;
}

/// Repository yang gagal memulihkan (mis. dompetnya keburu dihapus).
class _NoRestoreRepo extends TransactionRepository {
  _NoRestoreRepo(super.db);

  @override
  Future<void> restore(Transaction tx) async => throw StateError('dompet sudah tidak ada');
}

Finder _row(String title) => find.byWidgetPredicate((w) => w is TxRow && w.title == title);

void main() {
  setUpAll(() => initializeDateFormatting('id'));

  testWidgets('dikelompokkan per hari + label tanggal + total bersih + badge AUTO', (tester) async {
    await _pump(tester);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Hari ini · Sel 8 Des'), findsOneWidget);
    expect(find.text('Kemarin · Sen 7 Des'), findsOneWidget);
    expect(find.text('Selasa 1 Des'), findsOneWidget);
    expect(find.text(rupiah(-43000, sign: true)), findsOneWidget);
    expect(find.text(rupiah(5500000, sign: true)), findsWidgets);
    expect(_row('Makan siang'), findsOneWidget);
    expect(find.text('GoPay · 12.10'), findsOneWidget);
    expect(find.text('AUTO'), findsOneWidget);
  });

  testWidgets('chip Keluar / Masuk / Auto memfilter', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(_row('Gaji Desember'), findsOneWidget);
    expect(_row('Makan siang'), findsNothing);

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(_row('Gaji Desember'), findsNothing);
    expect(_row('Ojek online'), findsOneWidget);

    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    expect(_row('Makan siang'), findsOneWidget);
    expect(_row('Ojek online'), findsNothing);
  });

  testWidgets('cari catatan/kategori/dompet (dengan jeda ketik) + tombol hapus pencarian', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'bca');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(_row('Gaji Desember'), findsOneWidget);
    expect(_row('Makan siang'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Nggak ketemu'), findsOneWidget);

    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pumpAndSettle();
    expect(_row('Makan siang'), findsOneWidget);
  });

  testWidgets('geser hapus → dialog; Batal → baris tetap & DB utuh', (tester) async {
    final c = await _pump(tester);
    final before = (await balances(c))[gopay];
    await tester.drag(_row('Ojek online'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsOneWidget);
    await tester.tap(find.widgetWithText(BrutalButton, 'Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsNothing);
    expect(_row('Ojek online'), findsOneWidget);
    expect(await allTx(c), hasLength(4));
    expect((await balances(c))[gopay], before);
    expect(find.text('Transaksi dihapus.'), findsNothing);
  });

  testWidgets('geser hapus → Hapus → hilang + saldo balik, Urungkan → kembali', (tester) async {
    final c = await _pump(tester);
    final before = (await balances(c))[gopay]!;
    await tester.drag(_row('Ojek online'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BrutalButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(_row('Ojek online'), findsNothing);
    expect(await allTx(c), hasLength(3));
    expect((await balances(c))[gopay], before + 18000);
    expect(find.text('Transaksi dihapus.'), findsOneWidget);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(await allTx(c), hasLength(4));
    expect((await balances(c))[gopay], before);
    expect(_row('Ojek online'), findsOneWidget);
  });

  testWidgets('aksi semantik "Hapus" lewat dialog yang sama', (tester) async {
    final c = await _pump(tester);
    // Handler aksi kustom "Hapus" yang dipanggil TalkBack/VoiceOver.
    void perform() {
      final semantics = tester.widget<Semantics>(find.ancestor(
        of: _row('Ojek online'),
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.customSemanticsActions != null),
      ));
      semantics.properties.customSemanticsActions![const CustomSemanticsAction(label: 'Hapus')]!();
    }

    perform();
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsOneWidget);
    await tester.tap(find.widgetWithText(BrutalButton, 'Batal'));
    await tester.pumpAndSettle();
    expect(await allTx(c), hasLength(4));

    perform();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BrutalButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(await allTx(c), hasLength(3));
    expect(_row('Ojek online'), findsNothing);
  });

  testWidgets('Urungkan gagal → snackbar pesan gagal, tanpa error', (tester) async {
    final db = await _seeded();
    final c = await pumpApp(tester, const HistoryScreen(), db: db, overrides: [
      transactionRepositoryProvider.overrideWith((ref) => _NoRestoreRepo(ref.watch(dbProvider))),
    ]);
    await c.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, false);
    await tester.pumpAndSettle();
    await tester.drag(_row('Ojek online'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BrutalButton, 'Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.text(undoFailedMessage), findsOneWidget);
    expect(await allTx(c), hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter dompet dari kartu Dompet, chip bisa dilepas', (tester) async {
    await _pump(tester, walletId: gopay);
    expect(find.text('Dompet: GoPay'), findsOneWidget);
    expect(_row('Makan siang'), findsOneWidget);
    expect(_row('Gaji Desember'), findsNothing);

    await tester.tap(find.byKey(const Key('history-wallet-chip')));
    await tester.pumpAndSettle();
    expect(find.text('Dompet: GoPay'), findsNothing);
    expect(_row('Gaji Desember'), findsOneWidget);
  });

  testWidgets('lazy load: 50 dulu, sisanya dimuat saat gulir ke bawah', (tester) async {
    final db = createTestDb();
    final r = TransactionRepository(db);
    for (var i = 0; i < 70; i++) {
      await r.add(type: TxType.expense, amount: 1000 + i, walletId: cash, categoryId: makan, note: 'Tx $i',
          date: DateTime(2026, 12, 8).subtract(Duration(hours: i * 5)));
    }
    final c = await _pump(tester, db: db);
    expect(c.read(historyControllerProvider(null)).limit, historyPageSize);
    expect(c.read(historyHasMoreProvider(null)), isTrue);

    for (var i = 0; i < 6; i++) {
      await tester.fling(find.byKey(const Key('history-list')), const Offset(0, -3000), 3000);
      await tester.pumpAndSettle();
    }
    expect(c.read(historyControllerProvider(null)).limit, historyPageSize * 2);
    expect(c.read(historyHasMoreProvider(null)), isFalse);
    expect(find.text('Muat lebih banyak'), findsNothing);
  });

  testWidgets('belum ada transaksi → Dompi mengajak mencatat', (tester) async {
    await _pump(tester, db: createTestDb());
    expect(find.text('Belum ada transaksi nih'), findsOneWidget);
  });

  testWidgets('tap baris → layar edit', (tester) async {
    await pumpRouterApp(tester, initialLocation: AppRoutes.history, db: await _seeded());
    await tester.tap(_row('Ojek online'));
    await tester.pumpAndSettle();
    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.text('Edit transaksi'), findsOneWidget);
  });

  testWidgets('tanpa overflow, target sentuh chip ≥ 44, tanpa tombol bersarang di 320×640', (tester) async {
    await _pump(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    expectMinTouch(tester, find.ancestor(of: find.text('Semua'), matching: find.byType(BrutalChip)));
    expectNoNestedButtons(tester);
  });

  test('label hari', () {
    final today = DateTime(2026, 12, 8);
    expect(historyDayLabel(DateTime(2026, 12, 8), today), 'Hari ini · Sel 8 Des');
    expect(historyDayLabel(DateTime(2026, 12, 7), today), 'Kemarin · Sen 7 Des');
    expect(historyDayLabel(DateTime(2026, 12, 5), today), 'Sabtu 5 Des');
    expect(historyDayLabel(DateTime(2025, 12, 3), today), 'Rabu 3 Des 2025');
  });

  testWidgets('v6: mutasi utang ber-dompet tampil netral, tidak masuk total hari', (tester) async {
    final db = await _seeded();
    final debts = DebtRepository(db);
    final id = await debts.add(
        person: 'Andi', direction: DebtDirection.theyOweMe, amount: 100000, walletId: bca,
        createdAt: DateTime(2026, 12, 8, 13));
    await debts.addPayment(id, 30000, date: DateTime(2026, 12, 8, 14), walletId: cash);
    // Tanpa dompet → tidak tampil.
    await debts.add(person: 'Budi', direction: DebtDirection.iOwe, amount: 5000);
    await _pump(tester, db: db);

    expect(_row('Dipinjamkan ke Andi'), findsOneWidget);
    expect(_row('Andi bayar'), findsOneWidget);
    expect(_row('Pinjam dari Budi'), findsNothing);
    final lent = tester.widget<TxRow>(_row('Dipinjamkan ke Andi'));
    expect((lent.kind, lent.meta), (TxRowKind.neutralOut, 'BCA · 13.00'));
    expect(tester.widget<TxRow>(_row('Andi bayar')).kind, TxRowKind.neutralIn);
    // Total hari ini tetap −43.000 (hanya transaksi).
    expect(find.text(rupiah(-43000, sign: true)), findsOneWidget);

    // Chip "Keluar" (pengeluaran) menyembunyikan mutasi utang.
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(_row('Dipinjamkan ke Andi'), findsNothing);
  });

  testWidgets('v6: struk tanpa jam → Riwayat tanpa jam (transaksi & piutangnya)', (tester) async {
    final db = await _seeded();
    await ReceiptRepository(db).saveReceipt(ReceiptDraft(
      merchant: 'Warung',
      purchasedAt: DateTime(2026, 12, 8),
      hasTime: false,
      walletId: bca,
      items: [
        ReceiptItemDraft(name: 'Nasi', unitPrice: 10000, categoryId: makan),
        ReceiptItemDraft(name: 'Teh', unitPrice: 4000, personName: 'Andi'),
      ],
    ));
    await _pump(tester, db: db);
    expect(tester.widget<TxRow>(_row('Nasi')).meta, 'BCA');
    expect(tester.widget<TxRow>(_row('Dipinjamkan ke Andi')).meta, 'BCA');
  });
}
