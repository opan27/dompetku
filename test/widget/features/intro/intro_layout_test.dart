// Intro & langkah nama panggilan muat satu layar (HP kecil & besar, teks
// sistem 1.15, status bar + gesture bar): tanpa overflow, tombol utama
// terlihat di atas gesture bar, termasuk saat keyboard muncul.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

const _top = 24.0, _gesture = 48.0;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Rect _button(WidgetTester tester, String label) => tester.getRect(find.widgetWithText(BrutalButton, label));

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name intro: tanpa overflow, Mulai di atas gesture bar, tanpa scroll', (tester) async {
      _systemBars(tester);
      await pumpRouterApp(tester, initialLocation: AppRoutes.intro, size: size);
      expect(tester.takeException(), isNull);
      expect(find.byType(Scrollable), findsNothing);
      final mulai = _button(tester, 'Mulai');
      expect(mulai.bottom + AppShadow.lPlus, lessThanOrEqualTo(size.height - _gesture));
      expect(tester.getRect(find.text('dompetku')).top, greaterThanOrEqualTo(_top));
      // Balon & Dompi tidak menimpa tombol.
      final bubble = tester.getRect(find.byType(SpeechBubble));
      expect(bubble.bottom + AppShadow.m, lessThanOrEqualTo(mulai.top));
      expect(bubble.left, greaterThanOrEqualTo(0));
      final dompi = find.byType(DompiMascot);
      if (dompi.evaluate().isNotEmpty) {
        expect(tester.getRect(dompi).bottom, lessThanOrEqualTo(mulai.top));
      }
      if (size.height > 800) expect(dompi, findsOneWidget);
    });

    testWidgets('$name nama: Lanjut & Nanti aja terlihat, juga saat keyboard muncul', (tester) async {
      _systemBars(tester);
      await pumpRouterApp(tester, initialLocation: AppRoutes.introName, size: size);
      expect(tester.takeException(), isNull);
      expect(_button(tester, 'Lanjut').bottom, lessThanOrEqualTo(size.height - _gesture));
      expect(tester.getRect(find.text('Nanti aja')).bottom, lessThanOrEqualTo(size.height - _gesture));
      expect(find.byType(DompiMascot), findsOneWidget);

      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final keyboardTop = size.height - 300;
      final lanjut = _button(tester, 'Lanjut');
      expect(lanjut.top, greaterThanOrEqualTo(_top));
      expect(lanjut.bottom, lessThanOrEqualTo(keyboardTop));
      expect(tester.getRect(find.byType(TextField)).bottom, lessThanOrEqualTo(lanjut.top));
      expect(tester.getRect(find.byType(TextField)).top, greaterThanOrEqualTo(_top));
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
