import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/dev/gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pumpGallery(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const GalleryScreen()));
  await tester.pumpAndSettle();
}

/// Gulir sampai bawah sambil memastikan tidak ada error layout/overflow.
Future<void> _scrollToEnd(WidgetTester tester) async {
  final scrollable = find.byType(Scrollable).first;
  for (var i = 0; i < 60; i++) {
    final pos = tester.state<ScrollableState>(scrollable).position;
    expect(tester.takeException(), isNull);
    if (pos.pixels >= pos.maxScrollExtent) break;
    await tester.drag(scrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
}

void main() {
  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('galeri tampil tanpa error/overflow di ${size.width.toInt()}×${size.height.toInt()}',
        (tester) async {
      await _pumpGallery(tester, size);
      expect(find.text('Galeri komponen'), findsOneWidget);
      await _scrollToEnd(tester);
      // Seksi terakhir ikut terbangun.
      expect(find.byType(BrutalBottomNav), findsOneWidget);
    });
  }

  testWidgets('galeri memuat semua komponen inti', (tester) async {
    await _pumpGallery(tester, const Size(390, 844));
    final seen = <Type>{};
    const expected = {
      BrutalBox, BrutalPressable, BrutalButton, BrutalIconButton, BrutalIcon, BrutalChip,
      BrutalTabs<String>, BrutalToggle, BrutalProgress, BrutalTextField, Keypad, SpeechBubble, BrutalBottomNav,
    };
    final scrollable = find.byType(Scrollable).first;
    for (var i = 0; i < 60; i++) {
      for (final t in expected) {
        if (find.byType(t).evaluate().isNotEmpty) seen.add(t);
      }
      final pos = tester.state<ScrollableState>(scrollable).position;
      if (pos.pixels >= pos.maxScrollExtent) break;
      await tester.drag(scrollable, const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(seen, expected);
  });

  testWidgets('demo keypad: nominal pakai rupiah, ganti ke mode PIN', (tester) async {
    await _pumpGallery(tester, const Size(390, 844));
    await tester.scrollUntilVisible(find.byType(Keypad), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Keypad));
    await tester.pumpAndSettle();
    final keypad = find.byType(Keypad);
    await tester.tap(find.descendant(of: keypad, matching: find.text('2')));
    await tester.tap(find.descendant(of: keypad, matching: find.text('5')));
    await tester.tap(find.descendant(of: keypad, matching: find.text('000')));
    await tester.pump();
    expect(find.text(rupiah(25000)), findsOneWidget);

    await tester.ensureVisible(find.text('PIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PIN'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: keypad, matching: find.text('000')), findsNothing);
    expect(find.byTooltip('Buka pakai sidik jari'), findsOneWidget);
  });

  testWidgets('demo chip filter & tabs bisa dipilih', (tester) async {
    await _pumpGallery(tester, const Size(390, 844));
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Auto'), 300, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    final auto = tester.widget<BrutalChip>(find.widgetWithText(BrutalChip, 'Auto'));
    expect(auto.selected, isTrue);

    await tester.scrollUntilVisible(find.text('Transfer'), 300, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
