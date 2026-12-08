import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('CountUpRupiah', () {
    testWidgets('naik dari 0 lalu berhenti tepat di nilai', (tester) async {
      await tester.pumpWidget(wrap(const CountUpRupiah(value: 1500000)));
      expect(find.text('Rp 0'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Rp 1.500.000'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Rp 1.500.000'), findsOneWidget);
    });

    testWidgets('nilai berubah: animasi ke nilai baru', (tester) async {
      await tester.pumpWidget(wrap(const CountUpRupiah(value: 1000)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(wrap(const CountUpRupiah(value: 5000)));
      await tester.pumpAndSettle();
      expect(find.text('Rp 5.000'), findsOneWidget);
    });

    testWidgets('kurangi gerak: langsung final', (tester) async {
      reduceMotion(tester);
      await tester.pumpWidget(wrap(const CountUpRupiah(value: 250000)));
      expect(find.text('Rp 250.000'), findsOneWidget);
    });

    testWidgets('tersembunyi: tampil samaran & label tanpa nominal', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const CountUpRupiah(value: 250000, hidden: true, semanticPrefix: 'Total saldo')));
      expect(find.text(hiddenRupiah), findsOneWidget);
      expect(find.bySemanticsLabel('Total saldo disembunyikan'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('250')), findsNothing);
      handle.dispose();
    });
  });

  group('BrutalLink', () {
    testWidgets('area sentuh ≥ 44, label & tap', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(BrutalLink(label: 'Lihat semua', semanticLabel: 'Lihat semua transaksi', onTap: () => taps++)));
      expectMinTouch(tester, find.byType(BrutalLink));
      expect(find.bySemanticsLabel('Lihat semua transaksi'), findsOneWidget);
      await tester.tap(find.text('Lihat semua'));
      expect(taps, 1);
      handle.dispose();
    });
  });

  group('TxRow amountHidden', () {
    testWidgets('nominal disamarkan, juga bagi pembaca layar', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const TxRow(
        title: 'Makan siang',
        amount: 25000,
        kind: TxRowKind.expense,
        color: AppColors.peach,
        amountHidden: true,
      )));
      expect(find.text(hiddenRupiah), findsOneWidget);
      expect(find.text('−Rp 25.000'), findsNothing);
      expect(find.bySemanticsLabel('Makan siang, keluar nominal disembunyikan'), findsOneWidget);
      handle.dispose();
    });
  });
}
