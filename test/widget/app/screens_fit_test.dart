// Sapuan layar utama di HP kecil & besar dengan status bar, gesture bar, dan
// teks sistem agak besar: tidak ada overflow, isi tidak ketutup gesture bar /
// nav bawah.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/lock/lock_harness.dart';
import '../helpers.dart';

const _top = 24.0, _gesture = 48.0, _textScale = 1.15;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = _textScale;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Batas bawah area aman: di atas gesture bar dan di atas nav bawah (kalau ada).
double _safeBottom(WidgetTester tester, Size size) {
  var bottom = size.height - _gesture;
  final nav = find.byType(BrutalBottomNav);
  if (nav.evaluate().isNotEmpty) bottom = tester.getRect(nav).top;
  return bottom;
}

/// Viewport scroll vertikal utama tidak masuk ke bawah gesture bar / nav,
/// dan isi paling bawah bisa digulir sampai terlihat.
Future<void> _expectScrollSafe(WidgetTester tester, Size size, String name) async {
  final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
  if (vertical.evaluate().isEmpty) return;
  final main = vertical.first;
  final safe = _safeBottom(tester, size);
  expect(tester.getRect(main).bottom, lessThanOrEqualTo(safe + 0.5), reason: '$name: viewport ketutup');
  final state = tester.state<ScrollableState>(main);
  state.position.jumpTo(state.position.maxScrollExtent);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: '$name: setelah gulir ke bawah');
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final label = '${size.width.toInt()}×${size.height.toInt()}';

    for (final route in [
      AppRoutes.home,
      AppRoutes.stats,
      AppRoutes.budget,
      AppRoutes.history,
      AppRoutes.wallets,
      AppRoutes.debts,
      AppRoutes.categories,
    ]) {
      testWidgets('$label $route: tanpa overflow, tidak ketutup gesture bar', (tester) async {
        _systemBars(tester);
        await pumpRouterApp(tester, initialLocation: route, size: size);
        expect(tester.takeException(), isNull);
        // Judul tidak masuk ke bawah status bar.
        final header = find.byType(BrutalScreenHeader);
        if (header.evaluate().isNotEmpty) {
          expect(tester.getRect(header.first).top, greaterThanOrEqualTo(_top));
        }
        await _expectScrollSafe(tester, size, route);
      });
    }

    testWidgets('$label ${AppRoutes.add}: Simpan di atas gesture bar', (tester) async {
      _systemBars(tester);
      await pumpRouterApp(tester, initialLocation: AppRoutes.add, size: size);
      expect(tester.takeException(), isNull);
      final save = tester.getRect(find.widgetWithText(BrutalButton, 'Simpan'));
      expect(save.bottom, lessThanOrEqualTo(size.height - _gesture));
    });

    testWidgets('$label PIN: keypad di atas gesture bar', (tester) async {
      _systemBars(tester);
      final h = LockHarness();
      await pumpRouterApp(
        tester,
        initialLocation: AppRoutes.lock,
        lockGuard: true,
        db: h.db,
        clock: h.clock.call,
        overrides: h.overrides,
        size: size,
      );
      expect(tester.takeException(), isNull);
      final keypad = tester.getRect(find.byType(Keypad));
      await _expectScrollSafe(tester, size, 'PIN');
      expect(tester.getRect(find.byType(Keypad)).bottom, lessThanOrEqualTo(size.height - _gesture),
          reason: 'awal: ${keypad.bottom}');
    });
  }
}
