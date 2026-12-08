import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('BrutalChip', () {
    testWidgets('badge statis bukan tombol', (tester) async {
      await tester.pumpWidget(wrap(const BrutalChip(label: 'JEBOL', color: AppColors.red, size: BrutalChipSize.large)));
      expect(find.text('JEBOL'), findsOneWidget);
      expect(find.byType(BrutalPressable), findsNothing);
      expect(tester.widget<BrutalBox>(find.byType(BrutalBox)).border, AppStroke.medium);
    });

    testWidgets('chip filter: area sentuh ≥ 44, terpilih hitam teks kuning', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(Row(mainAxisSize: MainAxisSize.min, children: [
        BrutalChip(label: 'Semua', selected: true, onTap: () => taps++),
        BrutalChip(label: 'Masuk', onTap: () {}),
      ])));
      for (final e in tester.widgetList(find.byType(BrutalPressable))) {
        expectMinTouch(tester, find.byWidget(e));
      }
      final selected = tester.widget<BrutalPressable>(find.byType(BrutalPressable).first);
      expect(selected.color, AppColors.ink);
      expect(selected.shadow, AppShadow.none);
      expect(tester.widget<Text>(find.text('Semua')).style!.color, AppColors.yellow);
      expect(
        tester.getSemantics(find.byType(BrutalPressable).first),
        containsSemantics(label: 'Semua', isButton: true, isSelected: true),
      );
      await tester.tap(find.text('Semua'));
      expect(taps, 1);
      handle.dispose();
    });
  });

  group('BrutalTabs', () {
    testWidgets('mengganti nilai, sel aktif berwarna & ditandai selected', (tester) async {
      final handle = tester.ensureSemantics();
      var value = 'out';
      await tester.pumpWidget(wrap(StatefulBuilder(
        builder: (context, setState) => BrutalTabs<String>(
          items: const [
            BrutalTabItem(value: 'out', label: 'Keluar', activeColor: AppColors.peach),
            BrutalTabItem(value: 'in', label: 'Masuk', activeColor: AppColors.mint),
          ],
          value: value,
          onChanged: (v) => setState(() => value = v),
        ),
      )));
      expect(tester.getSize(find.byType(BrutalTabs<String>)).height, greaterThanOrEqualTo(AppSize.minTouch));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();
      expect(value, 'in');
      expect(find.bySemanticsLabel('Masuk'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Masuk')),
        containsSemantics(isButton: true, isSelected: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Keluar')),
        containsSemantics(isSelected: false),
      );
      // Sel ≥ 44 tinggi.
      final cell = find.ancestor(of: find.text('Masuk'), matching: find.byType(AnimatedContainer));
      expect(tester.getSize(cell).height, greaterThanOrEqualTo(AppSize.minTouch));
      handle.dispose();
    });
  });

  group('BrutalToggle', () {
    testWidgets('membalik nilai & area sentuh ≥ 44', (tester) async {
      final handle = tester.ensureSemantics();
      bool? got;
      await tester.pumpWidget(wrap(BrutalToggle(
        value: false,
        semanticLabel: 'Buka pakai sidik jari',
        onChanged: (v) => got = v,
      )));
      expectMinTouch(tester, find.byType(BrutalToggle));
      expect(
        tester.getSemantics(find.byType(BrutalToggle)),
        containsSemantics(label: 'Buka pakai sidik jari', hasToggledState: true, isToggled: false),
      );
      await tester.tap(find.byType(BrutalToggle));
      expect(got, isTrue);
      handle.dispose();
    });

    testWidgets('nonaktif tidak memanggil onChanged', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const BrutalToggle(value: true, semanticLabel: 'Kunci', onChanged: null)));
      await tester.tap(find.byType(BrutalToggle));
      await tester.pump();
      expect(
        tester.getSemantics(find.byType(BrutalToggle)),
        containsSemantics(isToggled: true, hasEnabledState: true, isEnabled: false),
      );
      handle.dispose();
    });
  });
}
