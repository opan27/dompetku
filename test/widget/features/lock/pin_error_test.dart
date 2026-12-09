import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/lock/pin_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'lock_harness.dart';

final _retry = find.text('Coba lagi');

void main() {
  testWidgets('hasPin melempar → pesan + Coba lagi; Coba lagi berhasil → layar buka kunci', (tester) async {
    final h = LockHarness();
    await h.pin.setPin('123456');
    final flaky = FlakyPinService(h.pin)..failHasPin = true;
    h.pinOverride = flaky;
    await h.pump(tester);

    expect(find.text(PinMessages.serviceError), findsOneWidget);
    expect(find.text('Kunci lagi ngadat'), findsOneWidget);
    expect(_retry, findsOneWidget);
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Coba lagi'));

    flaky.failHasPin = false;
    await tester.tap(_retry);
    await tester.pumpAndSettle();
    expect(flaky.hasPinCalls, 2);
    expect(find.text('Masukkan PIN'), findsOneWidget);
    expect(find.text(PinMessages.serviceError), findsNothing);
    expect(_retry, findsNothing);

    await enterPin(tester, '123456');
    expect(h.location(), AppRoutes.home);
  });

  testWidgets('verify melempar → pesan, keypad tetap bisa dipakai', (tester) async {
    final h = LockHarness();
    await h.pin.setPin('123456');
    final flaky = FlakyPinService(h.pin)..failVerify = true;
    h.pinOverride = flaky;
    await h.pump(tester);

    await enterPin(tester, '123456');
    expect(find.text(PinMessages.serviceError), findsOneWidget);
    expect(_retry, findsOneWidget);
    expect(h.location(), AppRoutes.lock);

    // Keypad tidak macet: ketik ulang langsung diproses.
    flaky.failVerify = false;
    await enterPin(tester, '123456');
    expect(flaky.verifyCalls, 2);
    expect(h.location(), AppRoutes.home);
  });

  testWidgets('verify melempar → Coba lagi mengulang verifikasi', (tester) async {
    final h = LockHarness();
    await h.pin.setPin('123456');
    final flaky = FlakyPinService(h.pin)..failVerify = true;
    h.pinOverride = flaky;
    await h.pump(tester);

    await enterPin(tester, '123456');
    flaky.failVerify = false;
    await tester.tap(_retry);
    await tester.pumpAndSettle();
    expect(flaky.verifyCalls, 2);
    expect(h.location(), AppRoutes.home);
  });

  testWidgets('setPin melempar → pesan; Coba lagi menyimpan PIN', (tester) async {
    final h = LockHarness();
    final flaky = FlakyPinService(h.pin)..failSetPin = true;
    h.pinOverride = flaky;
    await h.pump(tester);

    await enterPin(tester, '135790');
    await enterPin(tester, '135790');
    expect(find.text(PinMessages.serviceError), findsOneWidget);
    expect(await h.pin.hasPin(), isFalse);

    flaky.failSetPin = false;
    await tester.tap(_retry);
    await tester.pumpAndSettle();
    expect(find.text('PIN aman tersimpan!'), findsOneWidget);
    expect((await h.pin.verify('135790')).isOk, isTrue);
  });
}
