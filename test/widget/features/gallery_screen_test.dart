import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/dev/gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Galeri dipompa dengan "kurangi gerak" aktif supaya bob Dompi (loop) tidak
/// membuat pumpAndSettle menunggu selamanya.
Future<void> _pumpGallery(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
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
      DompiMascot, CategoryTile, TxRow, WalletCard, DashedDivider,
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

    // "Transfer" juga ada di WalletCard → batasi ke BrutalTabs.
    final transferTab = find.descendant(of: find.byType(BrutalTabs<String>), matching: find.text('Transfer'));
    await tester.scrollUntilVisible(transferTab, 300, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.tap(transferTab);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo keuangan: pilih kategori & dompet', (tester) async {
    await _pumpGallery(tester, const Size(390, 844));
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Kos'), 300, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kos'));
    await tester.pumpAndSettle();
    expect(tester.widget<CategoryTile>(find.widgetWithText(CategoryTile, 'Kos')).selected, isTrue);

    await tester.scrollUntilVisible(find.text('GoPay'), 300, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(find.text('Top up'), findsOneWidget); // BCA terpilih awal
    await tester.tap(find.text('GoPay'));
    await tester.pumpAndSettle();
    expect(tester.widget<WalletCard>(find.widgetWithText(WalletCard, 'GoPay')).selected, isTrue);
    expect(find.text('Top up'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo Dompi: semua mood tampil & tombol ganti mood', (tester) async {
    await _pumpGallery(tester, const Size(390, 844));
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Ganti mood'), 300, scrollable: scrollable);
    await tester.pumpAndSettle();
    for (final m in DompiMood.values) {
      expect(find.bySemanticsLabel(m.defaultLabel), findsAtLeastNWidgets(1));
    }
    expect(find.text('Interaktif: happy'), findsOneWidget);
    await tester.tap(find.text('Ganti mood'));
    await tester.pumpAndSettle();
    expect(find.text('Interaktif: wave'), findsOneWidget);
    expect(find.bySemanticsLabel(DompiMood.wave.defaultLabel), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo Dompi dengan animasi nyala: bisa dipompa berdurasi & dimatikan', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const GalleryScreen()));
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Ganti mood'), 300, scrollable: scrollable);
    await tester.pump(AppDuration.pop);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.ensureVisible(find.bySemanticsLabel('Animasi Dompi'));
    await tester.pump(AppDuration.pop);
    await tester.tap(find.bySemanticsLabel('Animasi Dompi'));
    await tester.pump(AppDuration.select);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
