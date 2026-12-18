// Layout M3 di HP kecil & besar (teks sistem 1.15, status bar & gesture
// bar): Beranda dengan paylater + kartu catat otomatis, sheet notifikasi,
// sheet Ubah draft, Catat dengan tombol scan + sheet sumber foto.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/home/home_screen.dart';
import 'package:dompetku/features/home/widgets/notif_draft_card.dart';
import 'package:dompetku/services/ocr/fake_receipt_scanner.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'home_m3_test.dart' show seedDrafts, seedPaylater;

const _top = 24.0, _gesture = 48.0;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

final _main = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// Isi sheet bisa digulir sampai [label] (tombol) utuh di atas gesture bar.
Future<void> _expectSheetFits(WidgetTester tester, Size size, Finder last) async {
  expect(tester.takeException(), isNull);
  final sheet = find.byType(BrutalSheet).last;
  expect(tester.getRect(sheet).top, greaterThanOrEqualTo(_top));
  final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
  final state = tester.state<ScrollableState>(scroll);
  state.position.jumpTo(state.position.maxScrollExtent);
  await tester.pumpAndSettle();
  expect(tester.getRect(last.last).bottom + AppShadow.m, lessThanOrEqualTo(size.height - _gesture));
  expect(tester.takeException(), isNull);
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name Beranda: paylater + kartu draft tanpa overflow', (tester) async {
      _systemBars(tester);
      final c = await pumpApp(tester, const HomeScreen(), size: size);
      await seedPaylater(c);
      await c.read(walletRepositoryProvider).add(
          name: 'Kredivo', kind: WalletKind.paylater, creditLimit: 99999999999, initialBalance: -99999999999);
      await seedDrafts(c, extra: 2);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.text('dompetku')).top, greaterThanOrEqualTo(_top));
      expect(find.byType(NotifDraftCard), findsOneWidget);
      // Tombol kartu draft ≥ 44 & tidak keluar kartu.
      final card = tester.getRect(find.byType(NotifDraftCard));
      for (final l in ['Simpan', 'Ubah', 'Abaikan']) {
        final b = find.descendant(of: find.byType(NotifDraftCard), matching: find.widgetWithText(BrutalButton, l));
        expectMinTouch(tester, b);
        expect(tester.getRect(b).right, lessThanOrEqualTo(card.right));
      }
      expect(tester.getRect(_main).bottom, lessThanOrEqualTo(size.height - _gesture + 0.5));
      final state = tester.state<ScrollableState>(_main);
      state.position.jumpTo(state.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name sheet notifikasi & sheet Ubah draft tidak ketutup', (tester) async {
      _systemBars(tester);
      final c = await pumpApp(tester, const HomeScreen(), size: size);
      await seedDrafts(c, extra: 2);
      await c.read(debtRepositoryProvider).add(
          person: 'Bapak Budi Santoso Wijayakusuma Hadinata', direction: DebtDirection.iOwe, amount: 99999999999,
          dueDate: DateTime(2026, 12, 1));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Notifikasi, 4 baru'));
      await tester.pumpAndSettle();
      await _expectSheetFits(tester, size, find.text('JATUH TEMPO'));

      Navigator.of(tester.element(find.byType(BrutalSheet))).pop();
      await tester.pumpAndSettle();
      final ubah = find.widgetWithText(BrutalButton, 'Ubah');
      await tester.ensureVisible(ubah);
      await tester.pumpAndSettle();
      await tester.tap(ubah);
      await tester.pumpAndSettle();
      await _expectSheetFits(tester, size, find.descendant(of: find.byType(BrutalSheet), matching: find.widgetWithText(BrutalButton, 'Simpan')));
    });

    testWidgets('$name Catat dengan tombol scan + sheet sumber foto', (tester) async {
      _systemBars(tester);
      await pumpApp(tester, const AddScreen(), size: size,
          overrides: [receiptScannerProvider.overrideWithValue(FakeReceiptScanner())]);
      expect(tester.takeException(), isNull);
      final save = tester.getRect(find.widgetWithText(BrutalButton, 'Simpan'));
      expect(save.bottom + AppShadow.l, lessThanOrEqualTo(size.height - _gesture));
      expectMinTouch(tester, find.byTooltip('Scan struk'));
      await tester.tap(find.byTooltip('Scan struk'));
      await tester.pumpAndSettle();
      await _expectSheetFits(tester, size, find.text('Galeri'));
    });
  }
}
