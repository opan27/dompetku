// Layar Tagihan rutin (T-31 UI): kosong, tambah lewat sheet, ubah & hapus
// (konfirmasi), sakelar aktif, sakelar pengingat (izin diberi/ditolak), dan
// ringkasan jatuh tempo terdekat (tagihan + utang + paylater).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/bills/widgets/bill_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'bills_test_utils.dart';

void main() {
  testWidgets('kosong: teks ajakan, ringkasan kosong, tombol tambah', (tester) async {
    await pumpBills(tester);
    expect(find.text('Tagihan rutin'), findsOneWidget);
    expect(find.text('Pengingat tagihan'), findsOneWidget);
    expect(find.text('Belum ada yang jatuh tempo. Aman, santai dulu!'), findsOneWidget);
    expect(find.textContaining('Belum ada tagihan'), findsOneWidget);
    expect(find.byType(BrutalDashedButton), findsOneWidget);
  });

  testWidgets('tambah tagihan: nama, nominal, kategori, tanggal → kartu + DB', (tester) async {
    final c = await pumpBills(tester);
    await tapVisible(tester, find.byType(BrutalDashedButton));
    expect(inSheet(find.text('Tambah tagihan')), findsOneWidget);
    await tester.enterText(fieldOf('Nama tagihan'), 'Kos Melati');
    await tester.enterText(fieldOf('Nominal'), '1500000');
    await tapVisible(tester, inSheet(find.widgetWithText(BrutalChip, 'Kos')));
    await tapVisible(tester, inSheet(find.widgetWithText(BrutalChip, 'BCA')));
    await tapVisible(tester, inSheet(find.text('Tanggal 8')));
    await tester.tap(find.byKey(const ValueKey('day-12')));
    await tester.pumpAndSettle();
    await tapVisible(tester, inSheet(find.widgetWithText(BrutalButton, 'Simpan')));
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text('Tagihan Kos Melati ditambah.'), findsOneWidget);

    final bill = await billNamed(c, 'Kos Melati');
    expect(bill!.amount, 1500000);
    expect(bill.dayOfMonth, 12);
    expect(bill.categoryId, kosId);
    expect(bill.walletId, bcaId);
    await tester.pumpAndSettle();
    expect(find.text('Rp 1.500.000 · tiap tgl 12'), findsOneWidget);
    expect(find.text('Kos · BCA'), findsOneWidget);
    // Ringkasan ikut: 12 Des = 4 hari lagi dari 8 Des.
    expect(find.descendant(of: find.byKey(const Key('due-summary')), matching: find.text('Kos Melati')),
        findsOneWidget);
    expect(find.text('12 DES'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('nama kosong → pesan error di sheet', (tester) async {
    await pumpBills(tester);
    await tapVisible(tester, find.byType(BrutalDashedButton));
    await tester.enterText(fieldOf('Nominal'), '50000');
    await tapVisible(tester, inSheet(find.widgetWithText(BrutalButton, 'Simpan')));
    expect(find.text('Nama tagihannya belum diisi.'), findsOneWidget);
    expect(find.byType(BrutalSheet), findsOneWidget);
  });

  testWidgets('ubah nominal lalu hapus dengan konfirmasi', (tester) async {
    final c = await pumpBills(tester, seed: (c) => addBill(c, 'Listrik', 300000, 20));
    await tapVisible(tester, find.bySemanticsLabel(RegExp(r'^Listrik, .*tiap tgl')));
    expect(inSheet(find.text('Ubah tagihan')), findsOneWidget);
    await tester.enterText(fieldOf('Nominal'), '350000');
    await tapVisible(tester, inSheet(find.widgetWithText(BrutalButton, 'Simpan')));
    expect((await billNamed(c, 'Listrik'))!.amount, 350000);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    await tapVisible(tester, find.bySemanticsLabel(RegExp(r'^Listrik, .*tiap tgl')));
    await tapVisible(tester, inSheet(find.widgetWithText(BrutalButton, 'Hapus tagihan')));
    expect(find.text('Hapus tagihan Listrik?'), findsOneWidget);
    await tester.tap(find.widgetWithText(BrutalButton, 'Ya, hapus'));
    await tester.pumpAndSettle();
    expect(await billNamed(c, 'Listrik'), isNull);
    expect(find.byType(BillCard), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('sakelar aktif menonaktifkan tagihan (hilang dari ringkasan)', (tester) async {
    final c = await pumpBills(tester, seed: (c) => addBill(c, 'Spotify', 55000, 9));
    expect(find.text('BESOK'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Tagihan Spotify aktif'));
    await tester.pumpAndSettle();
    expect((await billNamed(c, 'Spotify'))!.active, isFalse);
    expect(find.text('BESOK'), findsNothing);
  });

  testWidgets('pengingat: izin diberi → nyala; ditolak → tetap mati + snackbar', (tester) async {
    final fake = FakeReminderService();
    final c = await pumpBills(tester, reminders: fake);
    await tester.tap(find.bySemanticsLabel('Pengingat tagihan'));
    await tester.pumpAndSettle();
    expect(fake.permissionAsks, 1);
    expect(await reminderSetting(c), isTrue);
    expect(find.text('Sip! Kamu bakal diingetin H-3 dan hari H.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.bySemanticsLabel('Pengingat tagihan'));
    await tester.pumpAndSettle();
    expect(await reminderSetting(c), isFalse);
    expect(fake.permissionAsks, 1, reason: 'mematikan tidak minta izin');
    await tester.pump(const Duration(seconds: 3));

    fake.permission = false;
    await tester.tap(find.bySemanticsLabel('Pengingat tagihan'));
    await tester.pumpAndSettle();
    expect(await reminderSetting(c), isFalse);
    expect(find.textContaining('izin notifikasinya belum dikasih'), findsOneWidget);
    final toggle = tester.widget<BrutalToggle>(find.byWidgetPredicate(
        (w) => w is BrutalToggle && w.semanticLabel == 'Pengingat tagihan'));
    expect(toggle.value, isFalse);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('ringkasan jatuh tempo: maks 3, gabung utang & paylater, urut tanggal', (tester) async {
    await pumpBills(tester, seed: (c) async {
      await addBill(c, 'Kos', 1500000, 25);
      await addBill(c, 'Wifi', 350000, 10);
      await c.read(debtRepositoryProvider).add(
          person: 'Andi', direction: DebtDirection.iOwe, amount: 75000, dueDate: DateTime(2026, 12, 8));
      final pl = await c.read(walletRepositoryProvider).add(name: 'SPayLater', kind: WalletKind.paylater, dueDay: 15);
      await c.read(transactionRepositoryProvider).add(
          type: TxType.expense, amount: 120000, walletId: pl, categoryId: 1, date: DateTime(2026, 12, 1));
    });
    final summary = find.byKey(const Key('due-summary'));
    Finder inSummary(String t) => find.descendant(of: summary, matching: find.text(t));
    expect(inSummary('Bayar utang ke Andi'), findsOneWidget);
    expect(inSummary('HARI INI'), findsOneWidget);
    expect(inSummary('Wifi'), findsOneWidget);
    expect(inSummary('2 HARI LAGI'), findsOneWidget);
    expect(inSummary('Bayar tagihan SPayLater'), findsOneWidget);
    expect(inSummary('Rp 120.000'), findsOneWidget);
    expect(inSummary('Kos'), findsNothing, reason: 'cuma 3 terdekat');
  });

  testWidgets('target sentuh & tanpa tombol bersarang', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBills(tester, seed: (c) => addBill(c, 'Listrik', 300000, 20));
    expectMinTouch(tester, find.byType(BrutalToggle).first);
    expectMinTouch(tester, find.byType(BrutalDashedButton));
    expectNoNestedButtons(tester);
    semantics.dispose();
  });
}
