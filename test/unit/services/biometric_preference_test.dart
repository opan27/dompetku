import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/biometric_preference.dart';
import 'package:dompetku/services/biometric_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repositories/test_db.dart';
import 'fakes.dart';

void main() {
  late AppDatabase db;
  late FakeBiometricService bio;
  late ProviderContainer container;
  late BiometricPreference pref;

  setUp(() {
    db = newTestDb();
    bio = FakeBiometricService();
    container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      biometricServiceProvider.overrideWithValue(bio),
    ]);
    pref = container.read(biometricPreferenceProvider);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<bool?> stored() =>
      container.read(settingsRepositoryProvider).getBool(SettingKeys.bioEnabled);

  test('default false walau perangkat mendukung (tidak aktif otomatis)',
      () async {
    expect(await pref.isEnabled(), isFalse);
    expect(await container.read(biometricEnabledProvider.future), isFalse);
    expect(await pref.shouldPromptOnUnlock(), isFalse);
    expect(await stored(), isNull);
    expect(bio.authCalls, 0);
  });

  test('setEnabled(true) + sidik jari lolos → tersimpan true di settings',
      () async {
    expect(await pref.setEnabled(true), BiometricToggleResult.enabled);
    expect(bio.authCalls, 1);
    expect(await stored(), isTrue);
    expect(await pref.shouldPromptOnUnlock(), isTrue);
  });

  test('setEnabled(true) gagal kalau authenticate false', () async {
    bio.authResult = false;
    expect(await pref.setEnabled(true), BiometricToggleResult.failed);
    expect(await stored(), isNull);
    expect(await pref.isEnabled(), isFalse);
  });

  test('setEnabled(true) gagal kalau tidak tersedia (tanpa minta jari)',
      () async {
    bio.available = false;
    expect(await pref.setEnabled(true), BiometricToggleResult.unavailable);
    expect(bio.authCalls, 0);
    expect(await pref.isEnabled(), isFalse);
  });

  test('setEnabled(false) langsung mematikan tanpa verifikasi', () async {
    await pref.setEnabled(true);
    expect(await pref.setEnabled(false), BiometricToggleResult.disabled);
    expect(bio.authCalls, 1);
    expect(await stored(), isFalse);
  });

  test('biometricEnabledProvider ikut berubah', () async {
    final values = <bool>[];
    final sub = container.listen(biometricEnabledProvider,
        (_, next) => next.whenData(values.add));
    await container.read(biometricEnabledProvider.future);
    await pref.setEnabled(true);
    await pumpEventQueue();
    expect(values.last, isTrue);
    sub.close();
  });

  group('unlock', () {
    test('preferensi mati → false tanpa minta jari', () async {
      expect(await pref.unlock(), isFalse);
      expect(bio.authCalls, 0);
    });

    test('aktif tapi jari dihapus dari HP → false (pakai PIN)', () async {
      await pref.setEnabled(true);
      bio.available = false;
      expect(await pref.unlock(), isFalse);
    });

    test('aktif & lolos → true; gagal → false', () async {
      await pref.setEnabled(true);
      expect(await pref.unlock(), isTrue);
      expect(bio.lastReason, BiometricPreference.unlockReason);
      bio.authResult = false;
      expect(await pref.unlock(), isFalse);
    });
  });
}
