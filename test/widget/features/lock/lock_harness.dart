// Perangkat bantu test layar PIN & auto-lock: service PIN asli di atas
// secure storage in-memory (iterasi kecil, tanpa isolate), sidik jari palsu,
// jam palsu yang dipakai bersama oleh service, controller, dan auto-lock.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/lock/app_lock_controller.dart';
import 'package:dompetku/features/lock/pin_screen.dart';
import 'package:dompetku/services/biometric_service.dart';
import 'package:dompetku/services/ocr/receipt_photo_store.dart';
import 'package:dompetku/services/pin_service.dart';
import 'package:dompetku/services/secure_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../unit/services/fakes.dart';
import '../../helpers.dart';

class LockHarness {
  /// [skipIntro] `true` (bawaan) = Intro & nama panggilan dianggap sudah
  /// dilewati, jadi instalasi baru langsung ke Buat PIN di /lock (test PIN).
  /// `false` = alur pertama kali asli (Intro dulu).
  LockHarness({bool bioAvailable = false, bool bioAuth = true, this.skipIntro = true})
      : bio = FakeBiometricService(available: bioAvailable, authResult: bioAuth);

  final bool skipIntro;

  final clock = TestClock();
  final store = InMemorySecureStore();
  final FakeBiometricService bio;
  late final AppDatabase db = createTestDb();
  late final SecurePinService pin = SecurePinService(store, iterations: 1, clock: clock.call, useIsolate: false);
  late ProviderContainer container;

  /// Pengganti service PIN di provider (mis. pembungkus yang melempar error);
  /// null = pakai [pin] apa adanya.
  PinService? pinOverride;

  List<Override> get overrides => [
        secureStoreProvider.overrideWithValue(store),
        pinServiceProvider.overrideWithValue(pinOverride ?? pin),
        biometricServiceProvider.overrideWithValue(bio),
        // Tanpa path_provider di widget test: hapus folder foto = no-op.
        receiptPhotoStoreProvider.overrideWithValue(_NoopPhotoStore()),
        if (skipIntro)
          appLockProvider.overrideWith((ref) {
            final c = AppLockController(() => ref.read(clockProvider)(), introDone: true);
            ref.onDispose(c.dispose);
            return c;
          }),
      ];

  /// Simpan preferensi sidik jari langsung ke tabel settings.
  Future<void> setBioPref(bool on) => SettingsRepository(db).setBool(SettingKeys.bioEnabled, on);
  Future<bool> bioPref() async => await SettingsRepository(db).getBool(SettingKeys.bioEnabled) ?? false;

  /// Pompa app utuh dengan penjaga kunci aktif (mulai di /lock).
  Future<ProviderContainer> pump(WidgetTester tester, {String initialLocation = AppRoutes.lock}) async {
    container = await pumpRouterApp(
      tester,
      initialLocation: initialLocation,
      lockGuard: true,
      db: db,
      clock: clock.call,
      overrides: overrides,
    );
    return container;
  }

  String location() => container.read(routerProvider).routerDelegate.currentConfiguration.uri.path;
}

/// Ketik [pin] lewat keypad lalu tunggu verifikasi selesai.
Future<void> enterPin(WidgetTester tester, String pin) async {
  for (final d in pin.split('')) {
    await tester.tap(find.descendant(of: find.byType(PinScreen), matching: find.text(d)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Kirim urutan siklus hidup app ke background lalu kembali.
void sendLifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final s in states) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

const toBackground = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
const toForeground = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

/// Pembungkus [PinService] yang bisa disetel melempar error per method.
class FlakyPinService implements PinService {
  FlakyPinService(this.inner);

  final PinService inner;
  bool failHasPin = false;
  bool failSetPin = false;
  bool failVerify = false;
  int hasPinCalls = 0;
  int verifyCalls = 0;

  Never _boom() => throw StateError('secure storage rusak');

  @override
  Future<bool> hasPin() async {
    hasPinCalls++;
    if (failHasPin) _boom();
    return inner.hasPin();
  }

  @override
  Future<void> setPin(String pin) async {
    if (failSetPin) _boom();
    return inner.setPin(pin);
  }

  @override
  Future<PinVerifyResult> verify(String pin) async {
    verifyCalls++;
    if (failVerify) _boom();
    return inner.verify(pin);
  }

  @override
  Future<PinLockState> lockState() => inner.lockState();

  @override
  Future<void> resetFailures() => inner.resetFailures();

  @override
  Future<void> clear() => inner.clear();
}

class _NoopPhotoStore extends ReceiptPhotoStore {
  @override
  Future<void> deleteAll() async {}
}
