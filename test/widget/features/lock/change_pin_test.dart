// Ubah PIN dari Akun (Q3-6, PRD §6.11): PIN lama salah ditolak, konfirmasi
// beda ditolak, PIN baru = lama ditolak, sukses → PIN lama tak berlaku, PIN
// baru berlaku, salt berubah, snackbar. Plus layout HP kecil & besar.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/lock/change_pin_controller.dart';
import 'package:dompetku/features/lock/change_pin_screen.dart';
import 'package:dompetku/features/lock/pin_controller.dart' show PinMessages;
import 'package:dompetku/features/lock/widgets/pin_boxes.dart';
import 'package:dompetku/services/pin_service.dart';
import 'package:dompetku/services/secure_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../unit/services/fakes.dart';
import '../../helpers.dart';
import '../account/account_test_utils.dart';

const _old = '123456';
const _new = '654321';

class _Pin {
  final store = InMemorySecureStore();
  late final pin = SecurePinService(store, iterations: 1, useIsolate: false);

  List<Override> get overrides => [
        secureStoreProvider.overrideWithValue(store),
        pinServiceProvider.overrideWithValue(pin),
      ];

  List<int> salt() => SecurePinService.decodeV2(store.values[PinStorageKeys.pin]!)!.salt;
}

Future<void> _type(WidgetTester tester, String pin) async {
  for (final d in pin.split('')) {
    await tester.tap(find.descendant(of: find.byType(Keypad), matching: find.text(d)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<_Pin> _pumpScreen(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  final p = _Pin();
  await p.pin.setPin(_old);
  await pumpApp(tester, const ChangePinScreen(), overrides: p.overrides, size: size);
  return p;
}

void main() {
  testWidgets('PIN lama salah → ditolak, tetap di langkah 1, bisa ulang', (tester) async {
    final p = await _pumpScreen(tester);
    expect(find.text('Masukkan PIN lama'), findsOneWidget);
    expect(find.text('LANGKAH 1/3'), findsOneWidget);
    await _type(tester, '000000');
    expect(find.text(ChangePinMessages.wrongOld(4)), findsOneWidget);
    expect(find.text('Masukkan PIN lama'), findsOneWidget);
    await _type(tester, _old);
    expect(find.text('Bikin PIN baru'), findsOneWidget);
    expect((await p.pin.verify(_old)).isOk, isTrue, reason: 'PIN belum berubah');
  });

  testWidgets('konfirmasi beda → ditolak, ulang PIN baru, PIN lama tetap', (tester) async {
    final p = await _pumpScreen(tester);
    final saltBefore = p.salt();
    await _type(tester, _old);
    await _type(tester, '111111');
    expect(find.text('Ketik sekali lagi'), findsOneWidget);
    await _type(tester, '222222');
    expect(find.text(PinMessages.mismatch), findsOneWidget);
    expect(find.text('Bikin PIN baru'), findsOneWidget);
    expect(p.salt(), saltBefore);
    expect((await p.pin.verify(_old)).isOk, isTrue);
  });

  testWidgets('PIN baru sama dengan yang lama → ditolak', (tester) async {
    await _pumpScreen(tester);
    await _type(tester, _old);
    await _type(tester, _old);
    expect(find.text(ChangePinMessages.sameAsOld), findsOneWidget);
    expect(find.text('Bikin PIN baru'), findsOneWidget);
  });

  testWidgets('back di langkah konfirmasi → kembali ke PIN baru', (tester) async {
    await _pumpScreen(tester);
    await _type(tester, _old);
    await _type(tester, '111111');
    await tester.tap(find.byTooltip('Ulangi PIN baru'));
    await tester.pumpAndSettle();
    expect(find.text('Bikin PIN baru'), findsOneWidget);
    expect(find.text('LANGKAH 2/3'), findsOneWidget);
  });

  testWidgets('dari Akun: sukses → snackbar, PIN baru berlaku, salt baru', (tester) async {
    final p = _Pin();
    await p.pin.setPin(_old);
    final saltBefore = p.salt();
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.account, overrides: p.overrides);
    await tapRow(tester, menuRow('Ubah PIN'));
    expect(find.byType(ChangePinScreen), findsOneWidget);

    await _type(tester, _old);
    await _type(tester, _new);
    await _type(tester, _new);
    expect(find.byType(ChangePinScreen), findsNothing);
    expect(currentPath(c), AppRoutes.account);
    expect(find.text(ChangePinMessages.saved), findsOneWidget);

    expect(p.salt(), isNot(saltBefore));
    expect((await p.pin.verify(_old)).status, PinVerifyStatus.wrong);
    expect((await p.pin.verify(_new)).isOk, isTrue);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('5× PIN lama salah → terkunci, keypad mati', (tester) async {
    await _pumpScreen(tester);
    for (var i = 0; i < PinService.maxAttempts; i++) {
      await _type(tester, '000000');
    }
    expect(find.text('Tunggu sebentar, ya'), findsOneWidget);
    expect(tester.widget<Keypad>(find.byType(Keypad)).enabled, isFalse);
    // Biarkan hitung mundur selesai supaya tidak ada Timer tertinggal.
    await tester.pump(PinService.lockDuration + const Duration(seconds: 1));
  });

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';
    testWidgets('$name layout: tanpa overflow, keypad utuh di atas gesture bar', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpScreen(tester, size: size);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(PinBoxes)).top, greaterThanOrEqualTo(24));
      final keypad = tester.getRect(find.byType(Keypad));
      expect(keypad.bottom, lessThanOrEqualTo(size.height - 48));
      final back = find.byTooltip('Batal ubah PIN');
      expect(back.hitTestable(), findsOneWidget);
      expectMinTouch(tester, back);
      expect(tester.getRect(back).top, greaterThanOrEqualTo(24));
    });
  }
}

