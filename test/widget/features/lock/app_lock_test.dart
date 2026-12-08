import 'package:dompetku/app_router.dart';
import 'package:dompetku/features/lock/app_lock_controller.dart';
import 'package:dompetku/features/lock/pin_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'lock_harness.dart';

Future<LockHarness> _unlockedAt(WidgetTester tester, String location) async {
  final h = LockHarness();
  await h.pin.setPin('123456');
  await h.pump(tester);
  await enterPin(tester, '123456');
  h.container.read(routerProvider).go(location);
  await tester.pumpAndSettle();
  expect(h.location(), location);
  return h;
}

void main() {
  testWidgets('di background ≥ 60 dtk → terkunci; buka → kembali ke tab terakhir', (tester) async {
    final h = await _unlockedAt(tester, AppRoutes.stats);
    sendLifecycle(tester, toBackground);
    h.clock.now = h.clock.now.add(AppLockController.autoLockAfter);
    sendLifecycle(tester, toForeground);
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsOneWidget);
    expect(h.location(), AppRoutes.lock);

    // Back tidak bisa melewati kunci.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsOneWidget);

    await enterPin(tester, '123456');
    expect(h.location(), AppRoutes.stats);
  });

  testWidgets('di background < 60 dtk → tidak dikunci', (tester) async {
    final h = await _unlockedAt(tester, AppRoutes.account);
    sendLifecycle(tester, toBackground);
    h.clock.now = h.clock.now.add(const Duration(seconds: 59));
    sendLifecycle(tester, toForeground);
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsNothing);
    expect(h.location(), AppRoutes.account);
  });

  testWidgets('inactive saja (dialog sistem) tidak menghitung background', (tester) async {
    final h = await _unlockedAt(tester, AppRoutes.home);
    sendLifecycle(tester, [AppLifecycleState.inactive]);
    h.clock.now = h.clock.now.add(const Duration(minutes: 5));
    sendLifecycle(tester, [AppLifecycleState.resumed]);
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsNothing);
  });

  testWidgets('terkunci dari layar penuh → setelah buka ke /home', (tester) async {
    final h = await _unlockedAt(tester, AppRoutes.history);
    sendLifecycle(tester, toBackground);
    h.clock.now = h.clock.now.add(const Duration(minutes: 2));
    sendLifecycle(tester, toForeground);
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsOneWidget);
    await enterPin(tester, '123456');
    expect(h.location(), AppRoutes.home);
  });

  group('AppLockController', () {
    test('mulai terkunci, unlock → /home, lock memberi tahu listener', () {
      final clock = TestClock();
      final c = AppLockController(clock.call);
      addTearDown(c.dispose);
      var notified = 0;
      c.addListener(() => notified++);
      expect(c.isLocked, isTrue);
      expect(c.unlock(), AppRoutes.home);
      expect(c.isLocked, isFalse);
      c.lock();
      c.lock();
      expect(notified, 2);
      c.rememberLocation(AppRoutes.add);
      expect(c.unlock(), AppRoutes.home);
    });

    test('hidden lalu paused memakai waktu pertama', () {
      final clock = TestClock();
      final c = AppLockController(clock.call, locked: false);
      addTearDown(c.dispose);
      c.handleLifecycle(AppLifecycleState.hidden);
      clock.now = clock.now.add(const Duration(seconds: 40));
      c.handleLifecycle(AppLifecycleState.paused);
      clock.now = clock.now.add(const Duration(seconds: 20));
      c.handleLifecycle(AppLifecycleState.resumed);
      expect(c.isLocked, isTrue);
    });
  });
}
