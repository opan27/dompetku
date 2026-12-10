// Layar Utang & piutang di HP kecil & besar, teks sistem 1.15, status bar &
// gesture bar: tanpa overflow, isi paling bawah bisa digulir, tombol utama
// sheet tetap terlihat.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/whatsapp_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'debts_test_utils.dart';

const _top = 24.0, _gesture = 48.0;
const _huge = 99999999999; // 11 digit = batas nominal
const _longName = 'Bapak Budi Santoso Wijayakusuma Hadinata'; // 40 huruf

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Nama panjang, nominal raksasa, dicicil, lewat jatuh tempo, banyak lunas.
Future<void> _seedBig(ProviderContainer c) async {
  final repo = c.read(debtRepositoryProvider);
  final a = await addDebt(c, _longName, _huge,
      note: 'Pinjem buat modal usaha warung kopi di depan kampus', due: DateTime(2026, 9, 1));
  await repo.addPayment(a, 12345678901, date: DateTime(2026, 12, 1));
  await addDebt(c, 'Rina', 100000, due: DateTime(2027, 1, 20));
  await addDebt(c, 'Bagas', _huge, direction: DebtDirection.iOwe, due: DateTime(2026, 12, 9));
  for (var i = 0; i < 4; i++) {
    final id = await addDebt(c, '$_longName $i', _huge);
    await repo.markPaid(id);
  }
}

Future<void> _pump(WidgetTester tester, Size size, Future<void> Function(ProviderContainer c)? seed) async {
  _systemBars(tester);
  final c = await pumpRouterApp(tester,
      initialLocation: AppRoutes.debts,
      size: size,
      overrides: [whatsAppLauncherProvider.overrideWithValue(FakeWhatsApp())]);
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
}

/// Tanpa overflow, judul di bawah status bar, isi bisa digulir sampai
/// [last] terlihat utuh di atas gesture bar.
Future<void> _expectFits(WidgetTester tester, Size size, Finder last, String reason) async {
  expect(tester.takeException(), isNull, reason: reason);
  await scrollToTop(tester);
  expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(_top), reason: reason);
  final main = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
  final safe = size.height - _gesture;
  expect(tester.getRect(main).bottom, lessThanOrEqualTo(safe + 0.5), reason: '$reason: viewport ketutup');
  final state = tester.state<ScrollableState>(main);
  state.position.jumpTo(state.position.maxScrollExtent);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: '$reason: setelah gulir');
  expect(tester.getRect(last.last).bottom + AppShadow.lPlus, lessThanOrEqualTo(safe), reason: '$reason: ketutup');
}

Future<void> _expectSheetButton(WidgetTester tester, Size size, String label) async {
  expect(tester.takeException(), isNull);
  final sheet = find.byType(BrutalSheet);
  expect(tester.getRect(sheet).top, greaterThanOrEqualTo(_top));
  final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
  final state = tester.state<ScrollableState>(scroll);
  state.position.jumpTo(state.position.maxScrollExtent);
  await tester.pumpAndSettle();
  final button = tester.getRect(find.descendant(of: sheet, matching: find.widgetWithText(BrutalButton, label)));
  expect(button.bottom + AppShadow.lPlus, lessThanOrEqualTo(size.height - _gesture));
  expect(tester.takeException(), isNull);
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name kosong', (tester) async {
      await _pump(tester, size, null);
      await _expectFits(tester, size, find.byType(BrutalDashedButton), 'kosong');
    });

    testWidgets('$name berisi: nama panjang, nominal besar, lewat jatuh tempo, lunas dibuka', (tester) async {
      await _pump(tester, size, _seedBig);
      expect(find.text('LEWAT 98 HARI'), findsOneWidget);
      await tapVisible(tester, find.text('Sudah lunas (4)'));
      await _expectFits(tester, size, find.byKey(const ValueKey('paid-7')), 'piutang');
      await openTab(tester, 'Utang (');
      expect(find.text('BESOK'), findsOneWidget);
      await _expectFits(tester, size, find.byType(BrutalDashedButton), 'utang');
    });

    testWidgets('$name sheet detail + riwayat tidak ketutup', (tester) async {
      await _pump(tester, size, _seedBig);
      await tapVisible(tester, find.bySemanticsLabel(RegExp('^$_longName, Pinjem')));
      expect(find.byKey(const Key('payment-history')), findsOneWidget);
      await _expectSheetButton(tester, size, 'Hapus catatan');
    });

    testWidgets('$name sheet catat utang baru tidak ketutup', (tester) async {
      await _pump(tester, size, _seedBig);
      await tapVisible(tester, find.byType(BrutalDashedButton));
      await _expectSheetButton(tester, size, 'Simpan');
    });

    testWidgets('$name sheet catat cicilan tidak ketutup', (tester) async {
      await _pump(tester, size, _seedBig);
      await openTab(tester, 'Utang (');
      await tapVisible(tester, buttonLabeled('Catat cicilan ke Bagas'));
      await _expectSheetButton(tester, size, 'Simpan');
    });
  }
}
