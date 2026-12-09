import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_controller.dart' show undoFailedMessage;
import 'package:dompetku/features/add/add_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'add_harness.dart';

/// Repository yang selalu menolak simpan (uji tampilan pesan error).
/// Repository yang gagal memulihkan (mis. dompetnya keburu dihapus).
class _NoRestoreRepo extends TransactionRepository {
  _NoRestoreRepo(super.db);

  @override
  Future<void> restore(Transaction tx) async => throw StateError('dompet sudah tidak ada');
}

class _RejectingRepo extends TransactionRepository {
  _RejectingRepo(super.db);

  @override
  Future<int> add({
    required TxType type,
    required int amount,
    required int walletId,
    int? toWalletId,
    int? categoryId,
    String note = '',
    DateTime? date,
    TxSource source = TxSource.manual,
  }) async =>
      throw const TxValidationException('Dompet "Cash" sudah diarsipkan, pilih dompet lain ya.');
}

Future<(AppDatabase, int)> _seedExpense() => seededDb((r) => r.add(
    type: TxType.expense, amount: 18000, walletId: gopay, categoryId: transport, note: 'Ojek', date: DateTime(2026, 12, 7, 18)));

void main() {
  testWidgets('edit: form terisi data lama, simpan memperbarui transaksi', (tester) async {
    final (db, id) = await _seedExpense();
    final c = await pumpViaHost(tester, db: db, txId: id);
    expect(find.text('Edit transaksi'), findsOneWidget);
    expect(find.text('Rp 18.000'), findsOneWidget);
    expect(find.text('Kemarin'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Ojek'), findsOneWidget);
    expect(tester.widget<CategoryTile>(find.widgetWithText(CategoryTile, 'Transport')).selected, isTrue);
    expect(tester.widget<BrutalChip>(find.widgetWithText(BrutalChip, 'GoPay')).selected, isTrue);

    await tester.tap(find.byTooltip('Hapus'));
    await typeAmount(tester, ['5']);
    await tester.tap(find.text('Makan'));
    await tapSave(tester);

    final tx = (await allTx(c)).single;
    expect(tx.id, id);
    expect(tx.amount, 18005);
    expect(tx.categoryId, makan);
    expect(tx.date, DateTime(2026, 12, 7, 18), reason: 'tanggal lama dipertahankan');
    expect(find.byType(AddScreen), findsNothing);
    expect(find.text('Perubahan tersimpan!'), findsOneWidget);
  });

  testWidgets('edit: pengeluaran diubah jadi transfer memindah saldo', (tester) async {
    final (db, id) = await _seedExpense();
    final c = await pumpViaHost(tester, db: db, txId: id);
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    await tester.tap(walletChip('add-to-wallets', 'BCA'));
    await tester.pump();
    await tapSave(tester);

    final tx = (await allTx(c)).single;
    expect(tx.type, TxType.transfer);
    expect(tx.categoryId, isNull);
    final b = await balances(c);
    expect(b[gopay], -18000);
    expect(b[bca], 18000);
  });

  testWidgets('hapus: konfirmasi → terhapus, kembali, Urungkan memulihkan', (tester) async {
    final (db, id) = await _seedExpense();
    final c = await pumpViaHost(tester, db: db, txId: id);

    // Batal di dialog = tidak terhapus.
    await tester.tap(find.byTooltip('Hapus transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(await allTx(c), hasLength(1));

    await tester.tap(find.byTooltip('Hapus transaksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(await allTx(c), isEmpty);
    expect((await balances(c))[gopay], 0);
    expect(find.byType(AddScreen), findsNothing);
    expect(find.text('Transaksi dihapus.'), findsOneWidget);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    final back = (await allTx(c)).single;
    expect(back.id, id);
    expect(back.amount, 18000);
    expect((await balances(c))[gopay], -18000);
  });

  testWidgets('Urungkan gagal → snackbar pesan gagal, tanpa error', (tester) async {
    final (db, id) = await _seedExpense();
    final c = await pumpViaHost(tester, db: db, txId: id, overrides: [
      transactionRepositoryProvider.overrideWith((ref) => _NoRestoreRepo(ref.watch(dbProvider))),
    ]);
    await tester.tap(find.byTooltip('Hapus transaksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.text(undoFailedMessage), findsOneWidget);
    expect(await allTx(c), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit: transaksi yang sudah tidak ada menampilkan pesan', (tester) async {
    await pumpApp(tester, const AddScreen(txId: 999));
    expect(find.textContaining('sudah nggak ada'), findsOneWidget);
    expect(find.text('Simpan'), findsNothing);
  });

  testWidgets('error repository tampil apa adanya, layar tetap terbuka', (tester) async {
    await pumpViaHost(tester, overrides: [
      transactionRepositoryProvider.overrideWith((ref) => _RejectingRepo(ref.watch(dbProvider))),
    ]);
    await typeAmount(tester, ['1', '000']);
    await tapSave(tester);
    expect(find.text('Dompet "Cash" sudah diarsipkan, pilih dompet lain ya.'), findsOneWidget);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.text('Rp 1.000'), findsOneWidget, reason: 'isian tidak hilang');
  });

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('tanpa overflow di ${size.width.toInt()}×${size.height.toInt()} (semua tipe + edit)', (tester) async {
      final (db, id) = await _seedExpense();
      await pumpApp(tester, const AddScreen(), db: db, size: size);
      expect(tester.takeException(), isNull);
      for (final t in ['Masuk', 'Transfer', 'Keluar']) {
        await tester.tap(find.text(t));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: t);
      }
      await typeAmount(tester, ['9', '9', '000', '000', '000']);
      expect(find.text('Rp 99.000.000.000'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Tombol Simpan tetap terjangkau (scroll) di layar kecil.
      await tester.ensureVisible(find.text('Simpan'));
      expect(tester.getRect(find.widgetWithText(BrutalButton, 'Simpan')).bottom, lessThanOrEqualTo(size.height));

      await pumpApp(tester, AddScreen(txId: id), db: db, size: size);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Simpan & keypad muat tanpa scroll di 390×844', (tester) async {
    await pumpApp(tester, const AddScreen());
    final save = tester.getRect(find.widgetWithText(BrutalButton, 'Simpan'));
    expect(save.bottom, lessThanOrEqualTo(844));
  });

  testWidgets('aksesibilitas: tidak ada tombol bersarang, target sentuh ≥ 44', (tester) async {
    final handle = tester.ensureSemantics();
    final (db, id) = await _seedExpense();
    await pumpApp(tester, AddScreen(txId: id), db: db);
    expectNoNestedButtons(tester);
    for (final f in [
      find.byTooltip('Scan struk (segera hadir)'),
      find.byTooltip('Hapus transaksi'),
      find.byTooltip('Ganti tanggal'),
      find.widgetWithText(BrutalButton, 'Simpan'),
      find.widgetWithText(BrutalChip, 'Cash'),
      find.widgetWithText(CategoryTile, 'Makan'),
    ]) {
      expectMinTouch(tester, f);
    }
    expect(find.bySemanticsLabel('Nominal Rp 18.000'), findsOneWidget);
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    expectNoNestedButtons(tester);
    handle.dispose();
  });
}
