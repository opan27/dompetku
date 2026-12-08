import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('Nominal keypad (int rupiah)', () {
    test('applyAmountDigits & removeAmountDigit', () {
      expect(applyAmountDigits(0, '000'), 0);
      expect(applyAmountDigits(0, '5'), 5);
      expect(applyAmountDigits(25, '000'), 25000);
      expect(removeAmountDigit(25000), 2500);
      expect(removeAmountDigit(7), 0);
      // Maks 11 digit.
      expect(applyAmountDigits(12345678901, '2'), 12345678901);
      expect(applyAmountDigits(123456789, '000'), 123456789);
    });
  });

  group('Keypad', () {
    testWidgets('mode nominal: digit, 000, hapus, semua tombol ≥ 44', (tester) async {
      final handle = tester.ensureSemantics();
      final pressed = <String>[];
      var del = 0;
      await tester.pumpWidget(wrap(Keypad(onDigits: pressed.add, onBackspace: () => del++)));
      expect(find.byType(BrutalPressable), findsNWidgets(12));
      for (final e in tester.widgetList(find.byType(BrutalPressable))) {
        expectMinTouch(tester, find.byWidget(e));
      }
      await tester.tap(find.text('7'));
      await tester.tap(find.text('000'));
      await tester.tap(find.bySemanticsLabel('Hapus'));
      expect(pressed, ['7', '000']);
      expect(del, 1);
      expect(find.byTooltip('Hapus'), findsOneWidget);
      expect(tester.getSize(find.byType(BrutalPressable).first).height, AppSize.keyAmount);
      handle.dispose();
    });

    testWidgets('mode PIN: tanpa 000, slot sidik jari opsional', (tester) async {
      final handle = tester.ensureSemantics();
      var bio = 0;
      await tester.pumpWidget(wrap(Keypad(mode: KeypadMode.pin, onDigits: (_) {}, onBackspace: () {})));
      expect(find.text('000'), findsNothing);
      expect(find.bySemanticsLabel('Buka pakai sidik jari'), findsNothing);
      expect(find.byType(BrutalPressable), findsNWidgets(11));

      await tester.pumpWidget(wrap(Keypad(
        mode: KeypadMode.pin,
        onDigits: (_) {},
        onBackspace: () {},
        onBiometric: () => bio++,
      )));
      expect(find.byTooltip('Buka pakai sidik jari'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Buka pakai sidik jari'));
      expect(bio, 1);
      expect(tester.getSize(find.byType(BrutalPressable).first).height, AppSize.keyPin);
      handle.dispose();
    });
  });

  group('BrutalBottomNav', () {
    Widget app({required int index, required ValueChanged<int> onTap, required VoidCallback onAdd}) => MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            extendBody: true,
            bottomNavigationBar: BrutalBottomNav(currentIndex: index, onTap: onTap, onAdd: onAdd),
          ),
        );

    testWidgets('slot & tombol tengah bisa ditekan, area sentuh ≥ 44', (tester) async {
      final handle = tester.ensureSemantics();
      int? tapped;
      var add = 0;
      await tester.pumpWidget(app(index: 0, onTap: (i) => tapped = i, onAdd: () => add++));
      await tester.tap(find.text('Statistik'));
      expect(tapped, 1);
      await tester.tap(find.byTooltip('Catat transaksi'));
      expect(add, 1);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Catat transaksi')),
        containsSemantics(isButton: true),
      );
      expectMinTouch(tester, find.byType(BrutalPressable));
      for (final label in ['Beranda', 'Statistik', 'Target', 'Akun']) {
        expectMinTouch(tester, find.bySemanticsLabel(label));
      }
      handle.dispose();
    });

    testWidgets('slot aktif ditandai selected & label hijau', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(app(index: 3, onTap: (_) {}, onAdd: () {}));
      expect(tester.getSemantics(find.bySemanticsLabel('Akun')), containsSemantics(isSelected: true));
      expect(tester.getSemantics(find.bySemanticsLabel('Beranda')), containsSemantics(isSelected: false));
      expect(tester.widget<Text>(find.text('Akun')).style!.color, AppColors.green);
      expect(tester.getSize(find.byType(BrutalBottomNav)).height,
          AppSize.navHeight + AppSize.navCenterOverhang);
      handle.dispose();
    });
  });
}
