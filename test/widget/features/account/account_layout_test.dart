// Layar Akun & sheet periode budget di HP kecil & besar, teks sistem 1.15,
// status bar & gesture bar: tanpa overflow, menu terakhir tidak ketutup nav
// bawah, tombol Simpan sheet tetap terlihat.
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_test_utils.dart';

const _top = 24.0, _gesture = 48.0;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _tapInSheet(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    for (final flavor in AppFlavor.values) {
      testWidgets('$name layar Akun (${flavor.name}): tanpa overflow, menu terakhir di atas nav', (tester) async {
        _systemBars(tester);
        final c = await pumpAccount(tester, android: true, flavor: flavor, size: size);
        await c.read(settingsRepositoryProvider).setString(SettingKeys.nickname, 'Muhammad Taufan Hidayatullah');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(_top));
        // Dompi kartu profil tidak terpotong tepi atas list.
        final list = tester.getRect(accountScrollable);
        final dompi = find.descendant(of: find.byKey(const Key('account-list')), matching: find.byType(DompiMascot));
        expect(tester.getRect(dompi.first).top, greaterThanOrEqualTo(list.top));

        // List malas: ulangi sampai ujung benar-benar tercapai.
        final state = tester.state<ScrollableState>(accountScrollable);
        for (var i = 0; i < 5 && state.position.pixels < state.position.maxScrollExtent; i++) {
          state.position.jumpTo(state.position.maxScrollExtent);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        final nav = tester.getRect(find.byType(BrutalBottomNav));
        expect(nav.bottom, lessThanOrEqualTo(size.height));
        final last = tester.getRect(menuRow('Riwayat'));
        expect(last.bottom + AppShadow.l, lessThanOrEqualTo(nav.top), reason: 'menu terakhir ketutup nav');
      });
    }

    testWidgets('$name sheet periode budget: tombol Simpan terlihat', (tester) async {
      _systemBars(tester);
      await pumpAccount(tester, size: size);
      await tapRow(tester, menuRow('Periode budget'));
      await _tapInSheet(tester, find.byKey(const ValueKey('period-fixedDay')));
      expect(tester.takeException(), isNull);
      final sheet = find.byType(BrutalSheet);
      expect(tester.getRect(sheet).top, greaterThanOrEqualTo(_top));
      final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
      final state = tester.state<ScrollableState>(scroll);
      state.position.jumpTo(state.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final button = tester.getRect(inSheet(find.widgetWithText(BrutalButton, 'Simpan')));
      expect(button.bottom + AppShadow.lPlus, lessThanOrEqualTo(size.height - _gesture));
      expect(tester.takeException(), isNull);

      // Dialog tanggal 1–28 muat juga.
      await _tapInSheet(tester, find.byKey(const Key('period-day')));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const ValueKey('day-28')));
      expect(find.byKey(const ValueKey('day-28')).hitTestable(), findsOneWidget);
    });
  }
}
