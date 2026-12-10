import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/features/add/add_controller.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/saved/saved_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../helpers.dart';
import 'add_harness.dart';

void main() {
  testWidgets('tambah pengeluaran: nominal, kategori, catatan → tersimpan & kembali', (tester) async {
    final c = await pumpViaHost(tester);
    expect(find.text('Catat transaksi'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);

    await typeAmount(tester, ['2', '5', '000']);
    expect(find.text('Rp 25.000'), findsOneWidget);
    await tester.tap(find.text('Makan'));
    await tester.tap(find.byKey(const Key('add-note')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Nasi padang');
    await tester.tap(find.text('Simpan catatan'));
    await tester.pumpAndSettle();
    await tapSave(tester);

    final list = await allTx(c);
    expect(list, hasLength(1));
    final tx = list.single;
    expect(tx.type, TxType.expense);
    expect(tx.amount, 25000);
    expect(tx.walletId, cash, reason: 'dompet pertama terpilih otomatis');
    expect(tx.categoryId, makan);
    expect(tx.note, 'Nasi padang');
    expect(tx.date, testNow);
    expect((await balances(c))[cash], -25000);
    // Catat diganti layar Tersimpan (tanpa snackbar lama).
    expect(find.byType(AddScreen), findsNothing);
    expect(find.byType(SavedScreen), findsOneWidget);
    expect(find.text('Tersimpan! Gas terus!'), findsNothing);
  });

  testWidgets('tambah pemasukan: kategori pemasukan & dompet lain, nominal hijau', (tester) async {
    final c = await pumpApp(tester, const AddScreen());
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await typeAmount(tester, ['4', '2', '5', '000']);
    final amount = tester.widget<Text>(find.byKey(const Key('add-amount')));
    expect(amount.style?.color, const Color(0xFF12892C));
    await tester.tap(find.text('Gaji'));
    await tester.tap(walletChip('add-wallets', 'BCA'));
    await tester.pump();
    await tapSave(tester);

    final tx = (await allTx(c)).single;
    expect(tx.type, TxType.income);
    expect(tx.amount, 425000);
    expect(tx.walletId, bca);
    expect(tx.categoryId, gaji);
    expect((await balances(c))[bca], 425000);
  });

  testWidgets('isian awal dari kartu Dompet: tipe & dompet terpilih', (tester) async {
    final c = await pumpApp(tester, const AddScreen(initialType: TxType.income, walletId: bca));
    final s = c.read(addControllerProvider(const AddArgs(type: TxType.income, walletId: bca))).value!;
    expect(s.type, TxType.income);
    expect(s.walletId, bca);
  });

  testWidgets('isian awal dompet tak dikenal → dompet pertama', (tester) async {
    final c = await pumpApp(tester, const AddScreen(initialType: TxType.transfer, walletId: 999));
    final s = c.read(addControllerProvider(const AddArgs(type: TxType.transfer, walletId: 999))).value!;
    expect(s.type, TxType.transfer);
    expect(s.walletId, cash);
  });

  testWidgets('kategori sesuai tipe; transfer tanpa kategori', (tester) async {
    await pumpApp(tester, const AddScreen());
    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('Gaji'), findsNothing);

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Gaji'), findsOneWidget);
    expect(find.text('Makan'), findsNothing);

    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryTile), findsNothing);
    expect(find.text('Dari'), findsOneWidget);
    expect(find.text('Ke'), findsOneWidget);
  });

  testWidgets('ganti tipe mengosongkan kategori terpilih', (tester) async {
    final c = await pumpApp(tester, const AddScreen());
    await tester.tap(find.text('Makan'));
    await tester.pump();
    expect(c.read(addControllerProvider(const AddArgs())).value!.categoryId, makan);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(c.read(addControllerProvider(const AddArgs())).value!.categoryId, isNull);
  });

  testWidgets('transfer mengurangi dompet asal & menambah dompet tujuan', (tester) async {
    final c = await pumpApp(tester, const AddScreen());
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    await typeAmount(tester, ['5', '0', '000']);
    expect(saveEnabled(tester), isFalse, reason: 'tujuan belum dipilih');
    await tester.tap(walletChip('add-from-wallets', 'BCA'));
    await tester.pump();
    await tester.tap(walletChip('add-to-wallets', 'GoPay'));
    await tester.pump();
    expect(saveEnabled(tester), isTrue);
    await tapSave(tester);

    final tx = (await allTx(c)).single;
    expect(tx.type, TxType.transfer);
    expect(tx.walletId, bca);
    expect(tx.toWalletId, gopay);
    expect(tx.categoryId, isNull);
    final b = await balances(c);
    expect(b[bca], -50000);
    expect(b[gopay], 50000);
    expect(b[cash], 0);
  });

  testWidgets('dompet tujuan tidak boleh sama dengan asal', (tester) async {
    final c = await pumpApp(tester, const AddScreen());
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    await typeAmount(tester, ['9', '000']);
    // Dompet asal (Cash) tidak ditawarkan sebagai tujuan.
    expect(walletChip('add-from-wallets', 'Cash'), findsOneWidget);
    expect(walletChip('add-to-wallets', 'Cash'), findsNothing);

    // Dipaksa lewat controller pun ditolak.
    final ctrl = c.read(addControllerProvider(const AddArgs()).notifier);
    ctrl.pickToWallet(cash);
    await tester.pump();
    expect(c.read(addControllerProvider(const AddArgs())).value!.toWalletId, isNull);
    expect(saveEnabled(tester), isFalse);

    // Pilih asal = tujuan sekarang → ditukar, tetap beda.
    await tester.tap(walletChip('add-to-wallets', 'Dana'));
    await tester.pump();
    await tester.tap(walletChip('add-from-wallets', 'Dana'));
    await tester.pump();
    final s = c.read(addControllerProvider(const AddArgs())).value!;
    expect(s.walletId, 4);
    expect(s.toWalletId, cash);
    expect(s.canSave, isTrue);
  });

  testWidgets('nominal 0 tidak bisa disimpan', (tester) async {
    final c = await pumpApp(tester, const AddScreen());
    expect(saveEnabled(tester), isFalse);
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(await allTx(c), isEmpty);

    await typeAmount(tester, ['7']);
    expect(saveEnabled(tester), isTrue);
    await tester.tap(find.byTooltip('Hapus'));
    await tester.pump();
    expect(find.text('Rp 0'), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('nominal maks 11 digit', (tester) async {
    await pumpApp(tester, const AddScreen());
    await typeAmount(tester, ['9', '9', '000', '000', '000', '000']);
    expect(find.text('Rp 99.999.999.999'), findsNothing);
    expect(find.text('Rp 99.000.000.000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tanggal default hari ini, bisa diganti lewat date picker', (tester) async {
    final c = await pumpApp(tester, const AddScreen());
    expect(find.text('Hari ini'), findsOneWidget);
    await tester.tap(find.byTooltip('Ganti tanggal'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih tanggal'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(DatePickerDialog), matching: find.text('1')));
    await tester.tap(find.text('Pilih'));
    await tester.pumpAndSettle();
    expect(find.text('1 Des'), findsOneWidget);

    await typeAmount(tester, ['5', '000']);
    await tapSave(tester);
    expect((await allTx(c)).single.date, DateTime(2026, 12, 1, 10));
  });

  testWidgets('tombol scan struk tampil, belum aktif (segera hadir)', (tester) async {
    await pumpApp(tester, const AddScreen());
    final scan = find.byTooltip('Scan struk (segera hadir)');
    expect(scan, findsOneWidget);
    await tester.tap(scan);
    await tester.pump();
    expect(find.text('Scan struk segera hadir, sabar ya!'), findsOneWidget);
  });

  test('label tanggal', () async {
    await initializeDateFormatting('id');
    final today = DateTime(2026, 12, 8);
    expect(addDateLabel(DateTime(2026, 12, 8, 23), today), 'Hari ini');
    expect(addDateLabel(DateTime(2026, 12, 7, 1), today), 'Kemarin');
    expect(addDateLabel(DateTime(2026, 12, 1), today), '1 Des');
    expect(addDateLabel(DateTime(2025, 12, 31), today), '31 Des 2025');
  });
}
