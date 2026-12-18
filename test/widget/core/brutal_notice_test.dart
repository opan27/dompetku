import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('BrutalNotice: teks saja, tanpa tombol', (tester) async {
    await pumpApp(tester, const Scaffold(body: BrutalNotice(text: 'Struknya beda dikit nih')));
    expect(find.text('Struknya beda dikit nih'), findsOneWidget);
    expect(find.byType(BrutalButton), findsNothing);
  });

  testWidgets('BrutalNotice: tombol aksi ≥ 44 px dan bisa ditekan', (tester) async {
    var tapped = 0;
    await pumpApp(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: BrutalNotice(text: 'Piutang ini dari struk', actionLabel: 'Buka struk', onAction: () => tapped++),
        ),
      ),
    );
    final button = find.widgetWithText(BrutalButton, 'Buka struk');
    expectMinTouch(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tapped, 1);
  });
}
