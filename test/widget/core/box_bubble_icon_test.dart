import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

BoxDecoration _decorationOf(WidgetTester tester, Finder of) {
  final container = tester.widget<Container>(find.descendant(of: of, matching: find.byType(Container)).first);
  return container.decoration! as BoxDecoration;
}

void main() {
  testWidgets('BrutalBox: garis hitam & bayangan keras tanpa blur', (tester) async {
    await tester.pumpWidget(wrap(const BrutalBox(color: AppColors.yellow, shadow: AppShadow.xl, child: Text('Isi'))));
    expect(find.text('Isi'), findsOneWidget);
    final d = _decorationOf(tester, find.byType(BrutalBox));
    expect(d.color, AppColors.yellow);
    expect((d.border! as Border).top.width, AppStroke.thick);
    expect((d.border! as Border).top.color, AppColors.ink);
    expect(d.boxShadow, hasLength(1));
    expect(d.boxShadow!.single.blurRadius, 0);
    expect(d.boxShadow!.single.offset, const Offset(AppShadow.xl, AppShadow.xl));
  });

  testWidgets('BrutalBox: shadow 0 = tanpa bayangan', (tester) async {
    await tester.pumpWidget(wrap(const BrutalBox(shadow: AppShadow.none, child: Text('Polos'))));
    expect(_decorationOf(tester, find.byType(BrutalBox)).boxShadow, isEmpty);
  });

  testWidgets('SpeechBubble: teks tampil, ekor kiri/kanan', (tester) async {
    await tester.pumpWidget(wrap(const Column(mainAxisSize: MainAxisSize.min, children: [
      SpeechBubble(text: 'Halo! Aku Dompi'),
      SpeechBubble(text: 'Ekor kanan', tailRight: true),
    ])));
    expect(find.text('Halo! Aku Dompi'), findsOneWidget);
    final boxes = tester.widgetList<BrutalBox>(find.byType(BrutalBox)).toList();
    final left = boxes[0].borderRadius!;
    final right = boxes[1].borderRadius!;
    expect(left.bottomLeft, const Radius.circular(AppRadius.bubbleTail));
    expect(left.bottomRight, const Radius.circular(AppRadius.bubble));
    expect(right.bottomRight, const Radius.circular(AppRadius.bubbleTail));
    expect(boxes[0].border, AppStroke.medium);
  });

  testWidgets('SpeechBubble: bisa isi child bebas', (tester) async {
    await tester.pumpWidget(wrap(const SpeechBubble(child: Text('Judul'))));
    expect(find.text('Judul'), findsOneWidget);
  });

  testWidgets('BrutalIcon: semua ikon tergambar & disembunyikan dari pembaca layar', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(wrap(Wrap(children: [
      for (final i in BrutalIcons.values) BrutalIcon(i, fill: AppColors.mint),
    ])));
    expect(find.byType(SvgPicture), findsNWidgets(BrutalIcons.values.length));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(BrutalIcon).first), const Size.square(AppSize.icon));
    expect(
      find.descendant(of: find.byType(BrutalIcon).first, matching: find.byType(ExcludeSemantics)),
      findsOneWidget,
    );
    handle.dispose();
  });
}
