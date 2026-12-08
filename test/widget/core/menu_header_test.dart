import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('BrutalMenuRow & BrutalMenuGroup', () {
    testWidgets('baris bisa di-tap (jari & semantik), tinggi ≥ 56, chevron, pemisah putus-putus', (tester) async {
      final handle = tester.ensureSemantics();
      final log = <String>[];
      await tester.pumpWidget(wrap(BrutalMenuGroup(
        title: 'DATA',
        children: [
          BrutalMenuRow(icon: BrutalIcons.wallet, label: 'Dompet', sub: 'Atur dompet', onTap: () => log.add('dompet')),
          BrutalMenuRow(icon: BrutalIcons.backup, label: 'Backup', onTap: () => log.add('backup')),
          const BrutalMenuRow(icon: BrutalIcons.lock, label: 'Statis'),
        ],
      )));
      expect(find.text('DATA'), findsOneWidget);
      expect(find.byType(DashedDivider), findsNWidgets(2));
      final row = find.byType(BrutalMenuRow).first;
      expect(tester.getSize(row).height, greaterThanOrEqualTo(AppSize.menuRow));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Dompet, Atur dompet')),
        containsSemantics(isButton: true, hasTapAction: true),
      );
      await tester.tap(find.text('Dompet'));
      tester.semantics.tap(find.semantics.byLabel('Backup'));
      expect(log, ['dompet', 'backup']);
      // Baris statis tanpa chevron & tanpa aksi.
      expect(
        find.descendant(of: find.byType(BrutalMenuRow).last, matching: find.byType(BrutalIcon)),
        findsOneWidget,
      );
      expectNoNestedButtons(tester);
      handle.dispose();
    });
  });

  group('BrutalScreenHeader', () {
    testWidgets('tanpa riwayat: tanpa tombol kembali', (tester) async {
      await tester.pumpWidget(wrap(const BrutalScreenHeader(title: 'Dompet')));
      expect(find.text('Dompet'), findsOneWidget);
      expect(find.byTooltip('Kembali'), findsNothing);
    });

    testWidgets('showBack: tombol kembali ≥ 44 memanggil onBack', (tester) async {
      var back = 0;
      await tester.pumpWidget(wrap(BrutalScreenHeader(
        title: 'Riwayat',
        showBack: true,
        onBack: () => back++,
        trailing: const BrutalChip(label: 'Excel'),
      )));
      expect(find.text('Excel'), findsOneWidget);
      expectMinTouch(tester, find.byType(BrutalIconButton));
      await tester.tap(find.byTooltip('Kembali'));
      expect(back, 1);
    });
  });

  group('ComingSoonScreen', () {
    testWidgets('judul, Dompi melambai & "Segera hadir"', (tester) async {
      reduceMotion(tester);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: const ComingSoonScreen(title: 'Statistik', message: 'Lagi disiapin.'),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Statistik'), findsOneWidget);
      expect(find.text('Segera hadir'), findsOneWidget);
      expect(find.text('Lagi disiapin.'), findsOneWidget);
      expect(tester.widget<DompiMascot>(find.byType(DompiMascot)).mood, DompiMood.wave);
    });
  });
}
