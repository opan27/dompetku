// showBrutalSnack: dari layar → SnackBar biasa; dari dalam sheet → Overlay
// di atas sheet (Q2-12), aksi "Urungkan" jalan & area sentuh ≥ 44.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('dari layar: SnackBar Scaffold dengan aksi', (tester) async {
    var undone = 0;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => BrutalButton(
        label: 'Hapus',
        onPressed: () => showBrutalSnack(context, 'Dihapus.', actionLabel: 'Urungkan', onAction: () => undone++),
      ),
    )));
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byKey(const Key('brutal-snack')), findsNothing);
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(undone, 1);
  });

  testWidgets('dari sheet: tampil di atas sheet, Urungkan jalan, hilang setelah durasi', (tester) async {
    var undone = 0;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => BrutalButton(
        label: 'Buka',
        onPressed: () => showBrutalSheet<void>(
          context,
          (sheet) => BrutalSheet(title: 'Sheet', children: [
            BrutalButton(
              label: 'Hapus',
              onPressed: () =>
                  showBrutalSnack(sheet, 'Dihapus.', actionLabel: 'Urungkan', onAction: () => undone++),
            ),
          ]),
        ),
      ),
    )));
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    final snack = find.byKey(const Key('brutal-snack'));
    expect(snack, findsOneWidget);
    expectMinTouch(tester, find.widgetWithText(BrutalLink, 'Urungkan'));
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(snack, findsNothing, reason: 'tutup setelah aksi');

    // Tidak diketuk: hilang sendiri setelah AppDuration.undo.
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(snack, findsOneWidget);
    await tester.pump(AppDuration.undo);
    await tester.pumpAndSettle();
    expect(snack, findsNothing);
  });
}
