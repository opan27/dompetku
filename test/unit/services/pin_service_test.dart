import 'dart:math';

import 'package:dompetku/services/pin_service.dart';
import 'package:dompetku/services/secure_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late InMemorySecureStore store;
  late DateTime now;

  SecurePinService service({SecureStore? s, bool isolate = false, Random? random}) =>
      SecurePinService(s ?? store,
          iterations: 1000,
          clock: () => now,
          useIsolate: isolate,
          random: random);

  setUp(() {
    store = InMemorySecureStore();
    now = DateTime(2026, 12, 8, 10);
  });

  group('simpan & verifikasi', () {
    test('awalnya belum ada PIN', () async {
      final pin = service();
      expect(await pin.hasPin(), isFalse);
      expect((await pin.verify('123456')).status, PinVerifyStatus.noPin);
    });

    test('setPin → hasPin, format v2, PIN tidak tersimpan polos', () async {
      final pin = service();
      await pin.setPin('123456');
      expect(await pin.hasPin(), isTrue);

      final raw = store.values[PinStorageKeys.pin]!;
      expect(raw, startsWith(r'v2$1000$'));
      expect(store.values.values.any((v) => v.contains('123456')), isFalse);

      final parsed = SecurePinService.decodeV2(raw)!;
      expect(parsed.iterations, 1000);
      expect(parsed.salt, hasLength(16));
      expect(parsed.hash, hasLength(32));
    });

    test('verify benar & salah', () async {
      final pin = service();
      await pin.setPin('246810');
      expect((await pin.verify('246810')).isOk, isTrue);
      final wrong = await pin.verify('246811');
      expect(wrong.status, PinVerifyStatus.wrong);
      expect(wrong.attemptsLeft, 4);
    });

    test('salt acak beda per instalasi → hash beda untuk PIN sama', () async {
      final a = InMemorySecureStore();
      final b = InMemorySecureStore();
      await service(s: a, random: Random.secure()).setPin('111111');
      await service(s: b, random: Random.secure()).setPin('111111');
      final pa = SecurePinService.decodeV2(a.values[PinStorageKeys.pin]!)!;
      final pb = SecurePinService.decodeV2(b.values[PinStorageKeys.pin]!)!;
      expect(pa.salt, isNot(pb.salt));
      expect(pa.hash, isNot(pb.hash));
    });

    test('setPin ulang mengganti salt & PIN lama tidak berlaku', () async {
      final pin = service();
      await pin.setPin('111111');
      final first = store.values[PinStorageKeys.pin];
      await pin.setPin('222222');
      expect(store.values[PinStorageKeys.pin], isNot(first));
      expect((await pin.verify('111111')).isOk, isFalse);
      expect((await pin.verify('222222')).isOk, isTrue);
    });

    test('PIN harus 6 angka', () {
      final pin = service();
      for (final bad in ['12345', '1234567', 'abcdef', '12 456', '']) {
        expect(() => pin.setPin(bad), throwsArgumentError, reason: bad);
      }
    });

    test('format rusak dianggap salah, tidak crash', () async {
      store.values[PinStorageKeys.pin] = r'v2$abc$$';
      expect((await service().verify('123456')).status, PinVerifyStatus.wrong);
    });

    test('KDF lewat isolate compute memberi hasil yang sama', () async {
      final pin = service(isolate: true);
      await pin.setPin('135790');
      expect((await pin.verify('135790')).isOk, isTrue);
      expect((await service().verify('135790')).isOk, isTrue);
    });

    test('clear menghapus PIN & state kunci', () async {
      final pin = service();
      await pin.setPin('123456');
      await pin.verify('000000');
      await pin.clear();
      expect(await pin.hasPin(), isFalse);
      expect(store.values, isEmpty);
    });
  });

  group('migrasi starter lama', () {
    test('hash lama cocok → ditulis ulang v2 & kunci lama dihapus', () async {
      store.values[PinStorageKeys.legacyPinHash] =
          SecurePinService.legacyHash('654321');
      final pin = service();
      expect(await pin.hasPin(), isTrue);

      expect((await pin.verify('654321')).isOk, isTrue);
      expect(store.values.containsKey(PinStorageKeys.legacyPinHash), isFalse);
      expect(store.values[PinStorageKeys.pin], startsWith(r'v2$'));
      expect((await service().verify('654321')).isOk, isTrue);
    });

    test('hash lama + PIN salah → tidak dimigrasi', () async {
      final legacy = SecurePinService.legacyHash('654321');
      store.values[PinStorageKeys.legacyPinHash] = legacy;
      final r = await service().verify('000000');
      expect(r.status, PinVerifyStatus.wrong);
      expect(store.values[PinStorageKeys.legacyPinHash], legacy);
      expect(store.values.containsKey(PinStorageKeys.pin), isFalse);
    });

    test('legacyHash sama dengan rumus starter', () {
      // sha256('dompetku:123456')
      expect(SecurePinService.legacyHash('123456'), hasLength(64));
      expect(SecurePinService.legacyHash('123456'),
          isNot(SecurePinService.legacyHash('123457')));
    });

    test('kunci bio_enabled lama dihapus & diabaikan', () async {
      store.values[PinStorageKeys.legacyBioEnabled] = '1';
      await service().hasPin();
      expect(store.values.containsKey(PinStorageKeys.legacyBioEnabled), isFalse);
    });
  });

  group('penguncian 5× salah', () {
    Future<void> failTimes(SecurePinService pin, int n) async {
      for (var i = 0; i < n; i++) {
        await pin.verify('999999');
      }
    }

    test('salah ke-5 → terkunci 30 dtk, PIN benar pun ditolak', () async {
      final pin = service();
      await pin.setPin('123456');
      await failTimes(pin, 4);
      expect((await pin.lockState()).failedAttempts, 4);

      final fifth = await pin.verify('999999');
      expect(fifth.status, PinVerifyStatus.locked);
      expect(fifth.lockedUntil, now.add(const Duration(seconds: 30)));

      now = now.add(const Duration(seconds: 29));
      final during = await pin.verify('123456');
      expect(during.status, PinVerifyStatus.locked);
    });

    test('kunci bertahan setelah "restart" (instance baru, store sama)',
        () async {
      await service().setPin('123456');
      await failTimes(service(), 5);
      final restarted = service();
      expect((await restarted.lockState()).isLocked, isTrue);
      expect((await restarted.verify('123456')).status, PinVerifyStatus.locked);
    });

    test('setelah 30 dtk bisa coba lagi dengan 5 kesempatan baru', () async {
      final pin = service();
      await pin.setPin('123456');
      await failTimes(pin, 5);
      now = now.add(const Duration(seconds: 30));
      final state = await pin.lockState();
      expect(state.isLocked, isFalse);
      expect(state.failedAttempts, 0);
      expect((await pin.verify('999999')).attemptsLeft, 4);
      expect((await pin.verify('123456')).isOk, isTrue);
    });

    test('berhasil me-reset hitungan salah', () async {
      final pin = service();
      await pin.setPin('123456');
      await failTimes(pin, 3);
      await pin.verify('123456');
      expect((await pin.lockState()).failedAttempts, 0);
      expect((await pin.verify('999999')).attemptsLeft, 4);
    });

    test('resetFailures (mis. setelah sidik jari) membuka kunci', () async {
      final pin = service();
      await pin.setPin('123456');
      await failTimes(pin, 5);
      await pin.resetFailures();
      expect((await pin.lockState()).isLocked, isFalse);
    });

    test('jam dimundurkan tidak bikin terkunci lebih dari 30 dtk', () async {
      final pin = service();
      await pin.setPin('123456');
      await failTimes(pin, 5);
      now = now.subtract(const Duration(days: 1));
      final state = await pin.lockState();
      expect(state.lockedUntil, now.add(const Duration(seconds: 30)));
    });

    test('verify paralel tetap dihitung berurutan', () async {
      final pin = service();
      await pin.setPin('123456');
      await Future.wait(List.generate(5, (_) => pin.verify('999999')));
      expect((await pin.lockState()).isLocked, isTrue);
    });
  });

  test('iterationsFor: target ±250 ms, dibatasi min/maks', () {
    // 2,5 ms per 1000 iterasi → 100k iterasi = 250 ms.
    expect(SecurePinService.iterationsFor(2500), 100000);
    expect(SecurePinService.iterationsFor(100000), SecurePinService.minIterations);
    expect(SecurePinService.iterationsFor(1), SecurePinService.maxIterations);
    expect(SecurePinService.iterationsFor(0), SecurePinService.maxIterations);
  });

  test('FlutterSecureStore bekerja dengan mock flutter_secure_storage',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({
      PinStorageKeys.legacyPinHash: SecurePinService.legacyHash('112233'),
      PinStorageKeys.legacyBioEnabled: '1',
    });
    final s = FlutterSecureStore();
    final pin = service(s: s);
    expect((await pin.verify('112233')).isOk, isTrue);
    expect(await s.read(PinStorageKeys.legacyPinHash), isNull);
    expect(await s.read(PinStorageKeys.legacyBioEnabled), isNull);
    expect(await s.read(PinStorageKeys.pin), startsWith(r'v2$'));
  });
}
