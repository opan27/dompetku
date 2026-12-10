// Layout Dompet + paylater di HP kecil & besar (teks 1.15, status bar &
// gesture bar): kartu paylater terpilih, form paylater, pemilih tanggal.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'wallets_test_utils.dart';

const _top = 24.0, _gesture = 48.0;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _sheetFits(WidgetTester tester, Size size, Finder last) async {
  expect(tester.takeException(), isNull);
  final sheet = find.byType(BrutalSheet).last;
  expect(tester.getRect(sheet).top, greaterThanOrEqualTo(_top));
  final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
  final state = tester.state<ScrollableState>(scroll);
  state.position.jumpTo(state.position.maxScrollExtent);
  await tester.pumpAndSettle();
  expect(tester.getRect(last.last).bottom + AppShadow.lPlus, lessThanOrEqualTo(size.height - _gesture));
  expect(tester.takeException(), isNull);
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name kartu paylater terpilih + header utang tanpa overflow', (tester) async {
      _systemBars(tester);
      final handle = tester.ensureSemantics();
      await pumpWallets(tester, size: size, seed: (c) async {
        await c.read(walletRepositoryProvider).add(
            name: 'GoPayLater Keluarga Besar Sekali', kind: WalletKind.paylater,
            creditLimit: 99999999999, dueDay: 28, initialBalance: -99999999999);
        for (final id in [cashId, bcaId, gopayId, danaId]) {
          await c.read(walletRepositoryProvider).setArchived(id, true);
        }
      });
      expect(tester.takeException(), isNull);
      expect(find.text('Bayar tagihan'), findsOneWidget, reason: 'kartu pertama terpilih');
      expectMinTouch(tester, find.bySemanticsLabel(RegExp('^Bayar tagihan')));
      expectNoNestedButtons(tester);
      handle.dispose();
    });

    testWidgets('$name form paylater & pemilih tanggal tidak ketutup', (tester) async {
      _systemBars(tester);
      await pumpWallets(tester, size: size);
      await tapVisible(tester, find.text('Tambah dompet'));
      await tester.tap(find.descendant(of: find.byType(BrutalSheet), matching: find.text('Paylater')));
      await tester.pumpAndSettle();
      await _sheetFits(tester, size, find.widgetWithText(BrutalButton, 'Simpan'));
      await tapVisible(tester, find.byKey(const Key('due-day-field')));
      await _sheetFits(tester, size, find.widgetWithText(BrutalButton, 'Nggak ada jatuh tempo'));
      expectMinTouch(tester, find.byKey(const ValueKey('due-day-28')));
    });
  }
}
