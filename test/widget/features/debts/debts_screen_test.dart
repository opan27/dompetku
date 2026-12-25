// Layar Utang & piutang (T-30): ringkasan, tab, kartu, WA, lunas + Urungkan,
// cicilan, form tambah/ubah/hapus, riwayat cicilan + Urungkan di atas sheet.
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/debts/widgets/debt_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'debts_test_utils.dart';

void main() {
  testWidgets('ringkasan, jumlah per tab, isi kartu piutang', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpDebts(tester, seed: seedDebts);
    expect(find.bySemanticsLabel('Orang utang ke kamu Rp 250.000'), findsOneWidget);
    expect(find.bySemanticsLabel('Kamu utang Rp 100.000'), findsOneWidget);
    expect(find.text('Piutang (2)'), findsOneWidget);
    expect(find.text('Utang (1)'), findsOneWidget);
    expect(find.byType(DebtCard), findsNWidgets(2));
    expect(find.text('AN'), findsOneWidget);
    expect(find.text('Patungan tiket konser'), findsOneWidget);
    expect(find.text('Rp 150.000'), findsOneWidget);
    expect(find.text('3 HARI LAGI'), findsOneWidget);
    expect(find.text('20 DES'), findsOneWidget);
    expect(find.text('Udah bayar Rp 50.000 dari Rp 200.000'), findsOneWidget);
    expect(find.byType(BrutalProgress), findsOneWidget, reason: 'progress cuma kalau sudah dicicil');
    expectMinTouch(tester, buttonLabeled('Ingatkan Andi via WA'));
    expectMinTouch(tester, buttonLabeled('Tandai utang Andi lunas'));
    expectNoNestedButtons(tester);
    semantics.dispose();
  });

  testWidgets('tab Utang: tombol Catat cicilan, bukan WA', (tester) async {
    await pumpDebts(tester, seed: seedDebts);
    await openTab(tester, 'Utang (');
    expect(find.text('Bagas'), findsOneWidget);
    expect(find.text('Andi'), findsNothing);
    expect(buttonLabeled('Catat cicilan ke Bagas'), findsOneWidget);
    expect(find.text('Ingatkan via WA'), findsNothing);
  });

  testWidgets('Ingatkan via WA: pesan siap kirim; gagal → snackbar', (tester) async {
    final wa = FakeWhatsApp();
    await pumpDebts(tester, seed: seedDebts, wa: wa);
    await tapVisible(tester, buttonLabeled('Ingatkan Andi via WA'));
    expect(wa.sent.single,
        'Halo Andi! Cuma ngingetin soal utang Rp 150.000 (Patungan tiket konser, jatuh tempo 11 Des 2026). Makasih ya!');
    expect(find.text('WhatsApp nggak ketemu'), findsNothing);
    wa.ok = false;
    await tapVisible(tester, buttonLabeled('Ingatkan Rina via WA'));
    expect(find.text('WhatsApp nggak ketemu'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Lunas: konfirmasi → pindah ke Sudah lunas → Urungkan balik', (tester) async {
    final c = await pumpDebts(tester, seed: seedDebts);
    expect(find.text('Sudah lunas (1)'), findsOneWidget);
    await tapVisible(tester, buttonLabeled('Tandai utang Rina lunas'));
    expect(find.text('Rina udah bayar semua sisanya (Rp 100.000)?'), findsOneWidget);
    await tester.tap(find.text('Ya, lunas'));
    await tester.pumpAndSettle();
    expect((await debtOf(c, 'Rina')).isPaid, isTrue);
    expect(find.text('Piutang (1)'), findsOneWidget);
    expect(find.text('Sudah lunas (2)'), findsOneWidget);
    expect(find.text('Utang Rina lunas!'), findsOneWidget);
    // Bagian lunas bisa dibuka.
    await tapVisible(tester, find.text('Sudah lunas (2)'));
    expect(find.byKey(const ValueKey('paid-2')), findsOneWidget);
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect((await debtOf(c, 'Rina')).isPaid, isFalse);
    expect(find.text('Piutang (2)'), findsOneWidget);
  });

  testWidgets('Catat cicilan: maks sisa, lalu tersimpan', (tester) async {
    final c = await pumpDebts(tester, seed: seedDebts);
    await openTab(tester, 'Utang (');
    await tapVisible(tester, buttonLabeled('Catat cicilan ke Bagas'));
    expect(find.text('Sisa Rp 100.000'), findsOneWidget);
    await tester.enterText(fieldOf('Nominal cicilan'), '150000');
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.text('Kebanyakan, sisanya cuma Rp 100.000.'), findsOneWidget);
    await tester.enterText(fieldOf('Nominal cicilan'), '40000');
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect((await debtOf(c, 'Bagas')).debt.paid, 40000);
    expect(find.text('Kamu udah bayar Rp 40.000 dari Rp 100.000'), findsOneWidget);
    expect(find.text('Cicilan Rp 40.000 dicatat.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Catat utang baru: ikut tab aktif, validasi, tersimpan', (tester) async {
    final c = await pumpDebts(tester);
    expect(find.textContaining('Belum ada yang utang ke kamu'), findsOneWidget);
    await openTab(tester, 'Utang');
    await tapVisible(tester, find.byType(BrutalDashedButton));
    expect(find.text('Catat utang baru'), findsWidgets);
    await tapVisible(tester, inSheet(find.text('Simpan')));
    expect(find.text('Nama orangnya belum diisi.'), findsOneWidget);
    await tester.enterText(fieldOf('Nama orang'), 'Dodi');
    await tester.enterText(fieldOf('Nominal utang'), '25000');
    await tester.enterText(fieldOf('Catatan (boleh kosong)'), 'Kopi');
    // Form makin panjang (pilihan dompet v6): gulir isi sheet ke bawah.
    await tester.drag(inSheet(find.byType(SingleChildScrollView)).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tapVisible(tester, inSheet(find.text('Simpan')));
    final d = await debtOf(c, 'Dodi');
    expect(d.debt.direction, DebtDirection.iOwe);
    expect((d.debt.amount, d.debt.note, d.debt.dueDate), (25000, 'Kopi', null));
    expect(find.text('Utang (1)'), findsOneWidget);
    expect(find.text('Utang Dodi dicatat.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('detail: ubah nominal tak boleh di bawah yang dibayar; hapus catatan', (tester) async {
    final c = await pumpDebts(tester, seed: seedDebts);
    await tapVisible(tester, find.bySemanticsLabel(RegExp('^Andi, Patungan')));
    expect(find.text('Utang Andi'), findsOneWidget);
    await tester.enterText(fieldOf('Nominal utang'), '30000');
    await tapVisible(tester, inSheet(find.text('Simpan')));
    expect(find.textContaining('nggak boleh di bawah yang udah dibayar'), findsOneWidget);
    await tapVisible(tester, inSheet(find.text('Hapus catatan')));
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    final db = c.read(dbProvider);
    expect(await (db.select(db.debts)..where((d) => d.person.equals('Andi'))).get(), isEmpty);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('riwayat cicilan: hapus → snackbar Urungkan DI ATAS sheet → balik', (tester) async {
    final c = await pumpDebts(tester, seed: seedDebts);
    await tapVisible(tester, find.bySemanticsLabel(RegExp('^Andi, Patungan')));
    const label = 'Hapus cicilan Rp 50.000 tanggal 5 Des 2026';
    await tapVisible(tester, find.byTooltip(label));
    expect((await debtOf(c, 'Andi')).debt.paid, 0);
    expect(find.byType(BrutalSheet), findsOneWidget, reason: 'sheet tetap terbuka');
    expect(find.text('Belum ada cicilan.'), findsOneWidget);
    final undo = find.text('Urungkan');
    expect(undo, findsOneWidget);
    // Snackbar paling atas: ketukan di "Urungkan" kena snackbar, bukan sheet.
    final hit = tester.hitTestOnBinding(tester.getCenter(undo));
    final snack = tester.renderObject(find.byKey(const Key('brutal-snack')));
    expect(hit.path.any((e) => e.target == snack), isTrue);
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect((await debtOf(c, 'Andi')).debt.paid, 50000);
    expect(find.byTooltip(label), findsOneWidget);
  });

  testWidgets('v6: piutang dari dompet BCA → saldo turun; cicilan masuk ke dompet', (tester) async {
    final c = await pumpDebts(tester);
    Future<int> bcaBalance() async =>
        (await c.read(walletRepositoryProvider).watchWallets().first).singleWhere((w) => w.id == 2).balance;
    final before = await bcaBalance();

    await tapVisible(tester, find.byType(BrutalDashedButton));
    expect(inSheet(find.text('Uang keluar dari dompet')), findsOneWidget);
    // Bawaan "Tidak dari dompet" (perilaku lama).
    final none = tester.widget<BrutalChip>(find.byKey(const Key('debt-wallet-none')));
    expect(none.selected, isTrue);
    await tester.enterText(fieldOf('Nama orang'), 'Andi');
    await tester.enterText(fieldOf('Nominal utang'), '100000');
    await tapVisible(tester, find.byKey(const Key('debt-wallet-2')));
    await tapVisible(tester, inSheet(find.text('Simpan')));
    final d = await debtOf(c, 'Andi');
    expect(d.debt.walletId, 2);
    expect(await bcaBalance(), before - 100000);
    await tester.pump(const Duration(seconds: 3));

    // Utang ber-dompet: cicilan dari sheet kartu, bawaan dompet utangnya.
    await c.read(debtRepositoryProvider).add(
        person: 'Bagas', direction: DebtDirection.iOwe, amount: 100000, walletId: 2);
    expect(await bcaBalance(), before);
    await openTab(tester, 'Utang (');
    await tapVisible(tester, buttonLabeled('Catat cicilan ke Bagas'));
    expect(inSheet(find.text('Bayar dari dompet')), findsOneWidget);
    expect(tester.widget<BrutalChip>(inSheet(find.byKey(const Key('debt-wallet-2')))).selected, isTrue);
    await tester.enterText(fieldOf('Nominal cicilan'), '40000');
    await tapVisible(tester, inSheet(find.text('Simpan')));
    expect(await bcaBalance(), before - 40000);
    await tester.pump(const Duration(seconds: 3));
  });

  group('arah di form ubah', () {
    const hint = 'Hapus lalu buat ulang kalau salah arah';
    BrutalChip chip(WidgetTester tester, String label) =>
        tester.widget<BrutalChip>(inSheet(find.widgetWithText(BrutalChip, label)));

    testWidgets('sudah dicicil → terkunci; cicilan dihapus → terbuka lagi', (tester) async {
      final c = await pumpDebts(tester, seed: seedDebts);
      await tapVisible(tester, find.bySemanticsLabel(RegExp('^Andi, Patungan')));
      expect(inSheet(find.text(hint)), findsOneWidget);
      await tapVisible(tester, inSheet(find.text('Kamu utang ke dia')));
      expect(chip(tester, 'Dia utang ke kamu').selected, isTrue);
      expect(chip(tester, 'Kamu utang ke dia').selected, isFalse);

      await tapVisible(tester, find.byTooltip('Hapus cicilan Rp 50.000 tanggal 5 Des 2026'));
      expect(find.text(hint), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tapVisible(tester, inSheet(find.text('Kamu utang ke dia')));
      await tapVisible(tester, inSheet(find.text('Simpan')));
      expect((await debtOf(c, 'Andi')).debt.direction, DebtDirection.iOwe);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('pakai dompet → terkunci, isian lain tetap bisa disimpan', (tester) async {
      final c = await pumpDebts(tester, seed: (c) async {
        await c.read(debtRepositoryProvider).add(
            person: 'Eko', direction: DebtDirection.theyOweMe, amount: 50000, note: 'Bensin', walletId: 2);
      });
      await tapVisible(tester, find.bySemanticsLabel(RegExp('^Eko, Bensin')));
      expect(inSheet(find.text(hint)), findsOneWidget);
      await tapVisible(tester, inSheet(find.text('Kamu utang ke dia')));
      await tester.enterText(fieldOf('Nominal utang'), '60000');
      await tapVisible(tester, inSheet(find.text('Simpan')));
      final d = (await debtOf(c, 'Eko')).debt;
      expect((d.direction, d.amount, d.walletId), (DebtDirection.theyOweMe, 60000, 2));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('tanpa dompet & cicilan → arah masih bisa diganti', (tester) async {
      final c = await pumpDebts(tester, seed: seedDebts);
      await tapVisible(tester, find.bySemanticsLabel(RegExp('^Rina, Pinjam')));
      expect(find.text(hint), findsNothing);
      await tapVisible(tester, inSheet(find.text('Kamu utang ke dia')));
      await tapVisible(tester, inSheet(find.text('Simpan')));
      expect((await debtOf(c, 'Rina')).debt.direction, DebtDirection.iOwe);
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
