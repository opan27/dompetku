// Layar Tagihan rutin di HP kecil & besar, teks 1.15, status bar & gesture
// bar: tanpa overflow, isi terbawah bisa digulir, tombol sheet & dialog
// tanggal tidak ketutup.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/reminders/reminder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'bills_test_utils.dart';

const _top = 24.0, _gesture = 48.0;
const _longName = 'Cicilan motor bulanan dealer seberang'; // + angka = 38 huruf

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _seedBig(ProviderContainer c) async {
  for (var i = 0; i < 5; i++) {
    await addBill(c, '$_longName $i', 99999999999, 9 + i);
  }
  await c.read(debtRepositoryProvider).add(
      person: 'Bapak Budi Santoso Wijayakusuma Hadinata',
      direction: DebtDirection.iOwe,
      amount: 99999999999,
      dueDate: DateTime(2026, 9, 1));
}

Future<ProviderContainer> _pump(WidgetTester tester, Size size, {bool seed = true}) async {
  _systemBars(tester);
  final c = await pumpRouterApp(tester,
      initialLocation: AppRoutes.bills,
      size: size,
      overrides: [reminderServiceProvider.overrideWithValue(FakeReminderService())]);
  if (seed) await _seedBig(c);
  await tester.pumpAndSettle();
  return c;
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name layar berisi: tanpa overflow, tombol tambah di atas gesture bar', (tester) async {
      await _pump(tester, size);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(_top));
      expect(find.text('LEWAT 98 HARI'), findsOneWidget);
      final state = tester.state<ScrollableState>(mainScrollable);
      expect(tester.getRect(mainScrollable).bottom, lessThanOrEqualTo(size.height - _gesture + 0.5));
      state.position.jumpTo(state.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BrutalDashedButton)).bottom, lessThanOrEqualTo(size.height - _gesture));
    });

    testWidgets('$name sheet ubah: tombol hapus tidak ketutup', (tester) async {
      await _pump(tester, size);
      await tapVisible(tester, find.byKey(const ValueKey('bill-1')));
      expect(tester.takeException(), isNull);
      final sheet = find.byType(BrutalSheet);
      expect(tester.getRect(sheet).top, greaterThanOrEqualTo(_top));
      final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
      final st = tester.state<ScrollableState>(scroll);
      st.position.jumpTo(st.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final del = tester.getRect(inSheet(find.widgetWithText(BrutalButton, 'Hapus tagihan')));
      expect(del.bottom + AppShadow.l, lessThanOrEqualTo(size.height - _gesture));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name dialog tanggal muat, 31 terlihat', (tester) async {
      await _pump(tester, size, seed: false);
      await tapVisible(tester, find.byType(BrutalDashedButton));
      await tapVisible(tester, inSheet(find.text('Tanggal 8')));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const ValueKey('day-31')));
      await tester.pumpAndSettle();
      final r = tester.getRect(find.byKey(const ValueKey('day-31')));
      expect(r.bottom, lessThanOrEqualTo(size.height - _gesture));
      expect(r.right, lessThanOrEqualTo(size.width));
      expectMinTouch(tester, find.byKey(const ValueKey('day-31')));
      await tester.tap(find.byKey(const ValueKey('day-31')));
      await tester.pumpAndSettle();
      expect(inSheet(find.text('Tanggal 31')), findsOneWidget);
    });
  }
}
