import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('BrutalProgress', () {
    testWidgets('semua tone polos & bergaris tampil tanpa error', (tester) async {
      await tester.pumpWidget(wrap(Column(children: [
        for (final t in BrutalProgressTone.values) ...[
          BrutalProgress(value: 0.5, tone: t),
          BrutalProgress(value: 0.82, tone: t, striped: true, height: AppSize.progressLarge),
        ],
        const BrutalProgress(value: 0.3, color: AppColors.chartBlue, height: AppSize.progressSmall),
      ])));
      await tester.pumpAndSettle();
      expect(find.byType(BrutalProgress), findsNWidgets(7));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(BrutalProgress).last).height, AppSize.progressSmall);
    });

    testWidgets('nilai dipotong 0..1 dan dibacakan sebagai persen', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const Column(children: [
        BrutalProgress(value: 1.4, tone: BrutalProgressTone.danger, semanticLabel: 'Jebol'),
        BrutalProgress(value: double.nan, semanticLabel: 'Kosong'),
        BrutalProgress(value: 0.82, semanticLabel: 'Makan'),
      ])));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.bySemanticsLabel('Jebol')), containsSemantics(value: '100%'));
      expect(tester.getSemantics(find.bySemanticsLabel('Kosong')), containsSemantics(value: '0%'));
      expect(tester.getSemantics(find.bySemanticsLabel('Makan')), containsSemantics(value: '82%'));
      handle.dispose();
    });

    testWidgets('lebar isi beranimasi saat nilai berubah', (tester) async {
      Widget bar(double v) => wrap(SizedBox(width: 200, child: BrutalProgress(value: v)));
      await tester.pumpWidget(bar(0.2));
      await tester.pumpAndSettle();
      FractionallySizedBox fill() => tester.widget(find.byType(FractionallySizedBox));
      expect(fill().widthFactor, closeTo(0.2, 1e-9));
      await tester.pumpWidget(bar(0.8));
      await tester.pump(AppDuration.progress ~/ 2);
      expect(fill().widthFactor, inExclusiveRange(0.2, 0.8));
      await tester.pumpAndSettle();
      expect(fill().widthFactor, closeTo(0.8, 1e-9));
    });
  });

  group('BrutalTextField', () {
    testWidgets('label, hint, menerima input', (tester) async {
      final c = TextEditingController();
      addTearDown(c.dispose);
      String? changed;
      await tester.pumpWidget(wrap(BrutalTextField(
        label: 'Nama panggilan',
        hint: 'Ipin',
        controller: c,
        onChanged: (v) => changed = v,
      )));
      expect(find.text('Nama panggilan'), findsOneWidget);
      expect(find.text('Ipin'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Budi');
      expect(c.text, 'Budi');
      expect(changed, 'Budi');
      expect(tester.getSize(find.byType(TextField)).height, lessThanOrEqualTo(AppSize.field));
    });

    testWidgets('nonaktif, prefix & suffix tombol ikon', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(Column(mainAxisSize: MainAxisSize.min, children: [
        const BrutalTextField(hint: 'Mati', enabled: false),
        const SizedBox(height: 16),
        BrutalTextField(
          hint: 'Cari',
          height: AppSize.fieldSearch,
          prefix: const Icon(Icons.search),
          suffix: BrutalIconButton(
            icon: const BrutalIcon(BrutalIcons.eye),
            label: 'Lihat sandi',
            shadow: AppShadow.none,
            onPressed: () => taps++,
          ),
        ),
      ])));
      expect(tester.widget<TextField>(find.byType(TextField).first).enabled, isFalse);
      expect(find.byIcon(Icons.search), findsOneWidget);
      await tester.tap(find.byTooltip('Lihat sandi'));
      expect(taps, 1);
      expectMinTouch(tester, find.byType(BrutalIconButton));
      expect(tester.takeException(), isNull);
    });
  });
}
