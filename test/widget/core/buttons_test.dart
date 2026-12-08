import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('BrutalPressable', () {
    testWidgets('elemen kecil tetap punya area sentuh ≥ 44', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(BrutalPressable(
        onPressed: () => taps++,
        width: 20,
        height: 20,
        semanticLabel: 'Kecil',
        child: const SizedBox.shrink(),
      )));
      expectMinTouch(tester, find.byType(BrutalPressable));
      // Tap di pinggir area sentuh (di luar kotak visual 20 px) tetap kena.
      await tester.tapAt(tester.getTopLeft(find.byType(BrutalPressable)) + const Offset(2, 2));
      expect(taps, 1);
    });

    testWidgets('nonaktif: pudar & tidak bisa ditekan', (tester) async {
      await tester.pumpWidget(wrap(const BrutalPressable(onPressed: null, child: Text('Mati'))));
      await tester.tap(find.text('Mati'));
      await tester.pump();
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0.5);
    });

    testWidgets('selected diteruskan ke Semantics', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(BrutalPressable(
        onPressed: () {},
        selected: true,
        semanticLabel: 'Makan',
        child: const Text('Makan'),
      )));
      expect(
        tester.getSemantics(find.byType(BrutalPressable)),
        containsSemantics(label: 'Makan', isButton: true, isSelected: true, isEnabled: true),
      );
      handle.dispose();
    });
  });

  group('BrutalButton', () {
    testWidgets('memanggil onPressed & bergeser saat ditekan', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(BrutalButton(label: 'Simpan', onPressed: () => taps++)));
      final before = tester.getTopLeft(find.text('Simpan'));
      final gesture = await tester.startGesture(tester.getCenter(find.text('Simpan')));
      await tester.pumpAndSettle();
      final pressed = tester.getTopLeft(find.text('Simpan'));
      expect(pressed.dx, greaterThan(before.dx));
      expect(pressed.dy, greaterThan(before.dy));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Simpan')), before);
      expect(taps, 1);
      expect(tester.getSize(find.byType(BrutalPressable)).height, AppSize.buttonPrimary);
    });

    testWidgets('nonaktif tidak memanggil apa pun', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const BrutalButton(label: 'Simpan', onPressed: null)));
      await tester.tap(find.text('Simpan'), warnIfMissed: false);
      await tester.pump();
      expect(
        tester.getSemantics(find.byType(BrutalPressable)),
        containsSemantics(label: 'Simpan', isButton: true, hasEnabledState: true, isEnabled: false),
      );
      handle.dispose();
    });

    testWidgets('semua varian & ukuran ≥ 44, ikon ikut tampil', (tester) async {
      await tester.pumpWidget(wrap(SingleChildScrollView(
        child: Column(children: [
          for (final v in BrutalButtonVariant.values)
            for (final s in BrutalButtonSize.values) BrutalButton(label: '${v.name}-${s.name}', variant: v, size: s, onPressed: () {}),
          BrutalButton(label: 'Scan', icon: const BrutalIcon(BrutalIcons.scan), expand: false, onPressed: () {}),
        ]),
      )));
      for (final e in tester.widgetList(find.byType(BrutalPressable))) {
        expectMinTouch(tester, find.byWidget(e));
      }
      expect(find.byType(BrutalIcon), findsOneWidget);
      final danger = tester.widget<Text>(find.text('danger-large'));
      expect(danger.style!.color, AppColors.redText);
      expect(tester.takeException(), isNull);
    });
  });

  group('BrutalIconButton', () {
    testWidgets('punya label Semantics & tooltip, area sentuh ≥ 44', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(BrutalIconButton(
        icon: const BrutalIcon(BrutalIcons.back),
        label: 'Kembali',
        onPressed: () => taps++,
      )));
      expect(find.bySemanticsLabel('Kembali'), findsOneWidget);
      expect(find.byTooltip('Kembali'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Kembali')),
        containsSemantics(label: 'Kembali', isButton: true, isEnabled: true),
      );
      expectMinTouch(tester, find.byType(BrutalIconButton));
      await tester.tap(find.byType(BrutalIconButton));
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('badge tampil & tidak mengganggu label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(BrutalIconButton(
        icon: const BrutalIcon(BrutalIcons.bell),
        label: 'Notifikasi',
        onPressed: () {},
        badge: const BrutalChip(label: '3', color: AppColors.red),
      )));
      expect(find.text('3'), findsOneWidget);
      expect(find.bySemanticsLabel('3'), findsNothing);
      expect(find.bySemanticsLabel('Notifikasi'), findsOneWidget);
      handle.dispose();
    });
  });
}
