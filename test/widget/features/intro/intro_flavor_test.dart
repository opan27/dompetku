// Kalimat pembuka Intro per flavor: lite tidak menjanjikan catat otomatis.
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/features/intro/intro_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

void main() {
  testWidgets('lite (bawaan test): "Catat cepat"', (tester) async {
    await pumpApp(tester, const IntroScreen());
    expect(find.text(IntroScreen.leadFor(AppFlavor.lite)), findsOneWidget);
    expect(find.textContaining('otomatis'), findsNothing);
  });

  testWidgets('full: "Catat otomatis"', (tester) async {
    await pumpApp(tester, const IntroScreen(), overrides: [appFlavorProvider.overrideWithValue(AppFlavor.full)]);
    expect(find.text('Catat otomatis, budget jelas, nabung jadi seru bareng Dompi.'), findsOneWidget);
  });
}
