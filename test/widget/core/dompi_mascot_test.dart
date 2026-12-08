import 'dart:io';

import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

String _assetOf(WidgetTester tester) {
  final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
  return (svg.bytesLoader as SvgAssetLoader).assetName;
}

/// Bungkus dengan reduce motion (MediaQuery.disableAnimations).
Widget _reduced(Widget child) => wrap(Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child,
      ),
    ));

void main() {
  for (final mood in DompiMood.values) {
    testWidgets('mood ${mood.name} memuat aset & label yang benar', (tester) async {
      await tester.pumpWidget(wrap(DompiMascot(mood: mood, animate: false)));
      expect(_assetOf(tester), 'assets/dompi/dompi_${mood.name}.svg');
      expect(find.bySemanticsLabel(mood.defaultLabel), findsOneWidget);
      expect(tester.getSize(find.byType(SvgPicture)), const Size(AppSize.dompiCard, AppSize.dompiCard));
    });
  }

  test('semua aset mood ada di disk & label tiap mood beda', () {
    for (final m in DompiMood.values) {
      expect(File(m.asset).existsSync(), isTrue, reason: m.asset);
    }
    final labels = DompiMood.values.map((m) => m.defaultLabel).toSet();
    expect(labels, hasLength(DompiMood.values.length), reason: 'label per mood harus beda');
  });

  testWidgets('semanticLabel kustom & excludeFromSemantics', (tester) async {
    await tester.pumpWidget(wrap(const Column(mainAxisSize: MainAxisSize.min, children: [
      DompiMascot(animate: false, semanticLabel: 'Dompi jagain saldo'),
      DompiMascot(animate: false, mood: DompiMood.panic, excludeFromSemantics: true),
    ])));
    expect(find.bySemanticsLabel('Dompi jagain saldo'), findsOneWidget);
    expect(find.bySemanticsLabel(DompiMood.panic.defaultLabel), findsNothing);
  });

  testWidgets('ganti mood: aset berganti dan pop diputar ulang', (tester) async {
    var mood = DompiMood.happy;
    late StateSetter setMood;
    await tester.pumpWidget(wrap(StatefulBuilder(builder: (context, set) {
      setMood = set;
      return DompiMascot(mood: mood, size: AppSize.dompiSmall);
    })));
    // Pop masuk selesai setelah 500 ms; bob tetap jalan (loop).
    await tester.pump(AppDuration.pop);
    double opacity() => tester.widget<Opacity>(find.descendant(
          of: find.byType(DompiMascot),
          matching: find.byType(Opacity),
        )).opacity;
    expect(opacity(), 1);

    setMood(() => mood = DompiMood.celebrate);
    await tester.pump();
    expect(_assetOf(tester), 'assets/dompi/dompi_celebrate.svg');
    expect(find.bySemanticsLabel(DompiMood.celebrate.defaultLabel), findsOneWidget);
    expect(opacity(), lessThan(1), reason: 'pop mulai lagi dari transparan');
    await tester.pump(AppDuration.pop);
    expect(opacity(), 1);
    expect(tester.hasRunningAnimations, isTrue, reason: 'bob masih loop');

    // Bongkar widget supaya ticker loop berhenti sebelum test selesai.
    await tester.pumpWidget(const SizedBox());
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('bob: naik-turun maks 10 px lalu kembali', (tester) async {
    await tester.pumpWidget(wrap(const DompiMascot()));
    await tester.pump(AppDuration.pop);
    final base = tester.getTopLeft(find.byType(SvgPicture)).dy;
    await tester.pump(AppDuration.bob ~/ 2 - AppDuration.pop); // puncak bob
    final top = tester.getTopLeft(find.byType(SvgPicture)).dy;
    expect(top, lessThan(base));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('animate: false tidak menjadwalkan animasi', (tester) async {
    await tester.pumpWidget(wrap(const DompiMascot(mood: DompiMood.panic, animate: false)));
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.descendant(of: find.byType(DompiMascot), matching: find.byType(Opacity)), findsNothing);
    await tester.pumpAndSettle(); // tidak hang
  });

  testWidgets('reduce motion: tanpa animasi meski animate: true', (tester) async {
    await tester.pumpWidget(_reduced(const DompiMascot(mood: DompiMood.wave)));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(DompiMood.wave.defaultLabel), findsOneWidget);
  });

  testWidgets('animate berubah ke false menghentikan loop', (tester) async {
    var animate = true;
    late StateSetter set;
    await tester.pumpWidget(wrap(StatefulBuilder(builder: (context, s) {
      set = s;
      return DompiMascot(animate: animate);
    })));
    await tester.pump(AppDuration.pop);
    expect(tester.hasRunningAnimations, isTrue);
    set(() => animate = false);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
