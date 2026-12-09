// Tanggal & jam transaksi bisa diubah (PRD §6.4, QA Q-2).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/add/add_controller.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../helpers.dart';
import 'add_harness.dart';

const _args = AddArgs();

AddController _ctrl(ProviderContainer c) => c.read(addControllerProvider(_args).notifier);
DateTime _date(ProviderContainer c) => c.read(addControllerProvider(_args)).requireValue.date;

void main() {
  group('controller', () {
    testWidgets('setTime mengganti jam & menit, tanggal tetap', (tester) async {
      final c = await pumpApp(tester, const AddScreen());
      _ctrl(c).setDate(DateTime(2026, 12, 1));
      _ctrl(c).setTime(21, 5);
      expect(_date(c), DateTime(2026, 12, 1, 21, 5));
    });

    testWidgets('hari ini + jam belum lewat → dipotong ke sekarang', (tester) async {
      final c = await pumpApp(tester, const AddScreen());
      _ctrl(c).setTime(9, 30);
      expect(_date(c), DateTime(2026, 12, 8, 9, 30));
      _ctrl(c).setTime(23, 59);
      expect(_date(c), testNow);
    });

    testWidgets('pindah ke hari ini dari jam malam kemarin → dipotong ke sekarang', (tester) async {
      final c = await pumpApp(tester, const AddScreen());
      _ctrl(c).setDate(DateTime(2026, 12, 7));
      _ctrl(c).setTime(22, 0);
      expect(_date(c), DateTime(2026, 12, 7, 22));
      _ctrl(c).setDate(DateTime(2026, 12, 8));
      expect(_date(c), testNow);
    });

    test('label jam 24 jam', () async {
      await initializeDateFormatting('id');
      expect(addTimeLabel(DateTime(2026, 12, 8, 9, 5)), '09.05');
      expect(addTimeLabel(DateTime(2026, 12, 8, 21, 40)), '21.40');
    });
  });

  testWidgets('tombol jam: tampil HH.mm, ganti lewat time picker 24 jam, tersimpan', (tester) async {
    final c = await pumpApp(tester, const AddScreen());
    expect(find.text('10.00'), findsOneWidget);
    expectMinTouch(tester, find.byTooltip('Ganti jam'));

    // Ke kemarin dulu supaya jam berapa pun boleh.
    _ctrl(c).setDate(DateTime(2026, 12, 7));
    await tester.pump();

    await tester.tap(find.byTooltip('Ganti jam'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih jam'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
    expect(find.text('PM'), findsNothing, reason: 'format 24 jam');

    // Masuk mode ketik lalu isi 21:15.
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), '21');
    await tester.enterText(fields.at(1), '15');
    await tester.tap(find.text('Pilih'));
    await tester.pumpAndSettle();
    expect(find.text('21.15'), findsOneWidget);
    expect(find.text('Kemarin'), findsOneWidget);

    await typeAmount(tester, ['5', '000']);
    await tapSave(tester);
    expect((await allTx(c)).single.date, DateTime(2026, 12, 7, 21, 15));
  });

  testWidgets('time picker batal → jam tidak berubah', (tester) async {
    await pumpApp(tester, const AddScreen());
    await tester.tap(find.byTooltip('Ganti jam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('10.00'), findsOneWidget);
    expect(find.byType(BrutalButton), findsWidgets);
  });
}
