import 'package:dompetku/core/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bungkus komponen dengan tema Dompetku di tengah layar.
Widget wrap(Widget child) => MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24), child: child))),
    );

/// Pastikan ukuran [finder] memenuhi target sentuh minimum.
void expectMinTouch(WidgetTester tester, Finder finder) {
  final size = tester.getSize(finder);
  expect(size.width, greaterThanOrEqualTo(AppSize.minTouch), reason: 'lebar < 44');
  expect(size.height, greaterThanOrEqualTo(AppSize.minTouch), reason: 'tinggi < 44');
}
