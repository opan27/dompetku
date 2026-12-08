import 'package:dompetku/app_router.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('todayProvider dibaca ulang saat app kembali dibuka (resumed)', (tester) async {
    final clock = TestClock(DateTime(2026, 12, 8, 23, 50));
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.account, clock: clock.call);
    expect(c.read(todayProvider), DateTime(2026, 12, 8));

    // Lewat tengah malam selama di background: belum berubah sebelum resume.
    clock.now = DateTime(2026, 12, 9, 7);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(c.read(todayProvider), DateTime(2026, 12, 8));

    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(c.read(todayProvider), DateTime(2026, 12, 9));
  });

  testWidgets('helper: jam tetap & todayProvider tanpa Timer', (tester) async {
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.stats);
    expect(c.read(clockProvider)(), testNow);
    expect(c.read(todayProvider), DateTime(testNow.year, testNow.month, testNow.day));
    expect(c.read(todayProvider.notifier), isA<TestTodayNotifier>());
  });
}
