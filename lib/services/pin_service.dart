import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pbkdf2.dart';
import 'secure_store.dart';

/// Hasil [PinService.verify].
enum PinVerifyStatus {
  /// PIN cocok; hitungan salah di-reset.
  ok,

  /// PIN salah; lihat [PinVerifyResult.attemptsLeft].
  wrong,

  /// Sedang dikunci (atau baru saja terkunci karena salah ke-5);
  /// lihat [PinVerifyResult.lockedUntil]. PIN tidak dicek sama sekali.
  locked,

  /// Belum ada PIN tersimpan.
  noPin,
}

@immutable
class PinVerifyResult {
  const PinVerifyResult(this.status, {this.attemptsLeft = 0, this.lockedUntil});

  final PinVerifyStatus status;

  /// Sisa percobaan sebelum dikunci (hanya berarti saat [PinVerifyStatus.wrong]).
  final int attemptsLeft;

  /// Waktu kunci berakhir (saat [PinVerifyStatus.locked]).
  final DateTime? lockedUntil;

  bool get isOk => status == PinVerifyStatus.ok;

  @override
  String toString() =>
      'PinVerifyResult($status, attemptsLeft: $attemptsLeft, lockedUntil: $lockedUntil)';
}

/// Status penguncian saat ini (untuk hitung mundur di layar PIN).
@immutable
class PinLockState {
  const PinLockState({required this.failedAttempts, this.lockedUntil});

  /// Salah berturut-turut sejak berhasil/kunci terakhir.
  final int failedAttempts;

  /// Non-null jika sedang dikunci.
  final DateTime? lockedUntil;

  bool get isLocked => lockedUntil != null;
}

/// Penyimpanan & verifikasi PIN.
abstract interface class PinService {
  /// Panjang PIN (PRD §6.2).
  static const pinLength = 6;

  /// Salah berturut-turut sebelum dikunci.
  static const maxAttempts = 5;

  /// Lama kunci setelah [maxAttempts] salah.
  static const lockDuration = Duration(seconds: 30);

  Future<bool> hasPin();

  /// Simpan PIN baru (menimpa yang lama, reset hitungan salah).
  /// Melempar [ArgumentError] jika bukan [pinLength] digit angka.
  Future<void> setPin(String pin);

  /// Cek PIN + kelola penguncian (5× salah → kunci 30 dtk, tersimpan di
  /// secure storage sehingga tidak bisa diakali dengan restart app).
  Future<PinVerifyResult> verify(String pin);

  /// Status kunci saat ini (lockedUntil null jika kunci sudah lewat).
  Future<PinLockState> lockState();

  /// Reset hitungan salah, mis. setelah berhasil buka pakai sidik jari.
  Future<void> resetFailures();

  /// Hapus PIN & state kunci (dipakai "Hapus semua data").
  Future<void> clear();
}

/// Kunci secure storage.
abstract final class PinStorageKeys {
  /// Format: `v2$<iterasi>$<salt base64>$<hash base64>`.
  static const pin = 'pin_v2';
  static const failedAttempts = 'pin_failed_attempts';

  /// Epoch milidetik akhir kunci.
  static const lockedUntil = 'pin_locked_until';

  /// Starter lama: hex sha256('dompetku:' + pin). Dimigrasi saat verify.
  static const legacyPinHash = 'pin_hash';

  /// Starter lama: preferensi biometrik. Dihapus & diabaikan (sekarang di
  /// tabel settings, user ditanya ulang).
  static const legacyBioEnabled = 'bio_enabled';
}

/// Implementasi PBKDF2-HMAC-SHA256 + salt acak 16 byte di [SecureStore].
class SecurePinService implements PinService {
  /// [iterations] null = kalibrasi otomatis saat [setPin] (target
  /// ±[targetDuration] di HP ini, minimal [minIterations]). Test mengisi
  /// angka kecil supaya cepat.
  SecurePinService(
    this._store, {
    int? iterations,
    DateTime Function()? clock,
    Random? random,
    this.useIsolate = true,
  })  : _fixedIterations = iterations,
        _now = clock ?? DateTime.now,
        _random = random ?? Random.secure();

  static const formatVersion = 'v2';
  static const saltLength = 16;
  static const minIterations = 30000;
  static const maxIterations = 300000;
  static const targetDuration = Duration(milliseconds: 250);

  final SecureStore _store;
  final int? _fixedIterations;
  final DateTime Function() _now;
  final Random _random;

  /// false = hitung di isolate yang sama (hanya untuk test/benchmark).
  final bool useIsolate;

  bool _legacyCleaned = false;
  Future<void> _queue = Future.value();

  /// Jalankan berurutan supaya dua verify paralel tidak saling timpa
  /// hitungan salah.
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _cleanupLegacy() async {
    if (_legacyCleaned) return;
    await _store.delete(PinStorageKeys.legacyBioEnabled);
    _legacyCleaned = true;
  }

  @override
  Future<bool> hasPin() => _serial(() async {
        await _cleanupLegacy();
        return await _store.read(PinStorageKeys.pin) != null ||
            await _store.read(PinStorageKeys.legacyPinHash) != null;
      });

  @override
  Future<void> setPin(String pin) {
    if (!isValidPin(pin)) {
      throw ArgumentError.value('***', 'pin', 'PIN harus ${PinService.pinLength} angka');
    }
    return _serial(() async {
      await _cleanupLegacy();
      await _writeNewHash(pin);
      await _resetFailures();
    });
  }

  @override
  Future<PinVerifyResult> verify(String pin) => _serial(() async {
        await _cleanupLegacy();
        final lock = await _readLock();
        if (lock.isLocked) {
          return PinVerifyResult(PinVerifyStatus.locked,
              lockedUntil: lock.lockedUntil);
        }

        final stored = await _store.read(PinStorageKeys.pin);
        final legacy = stored == null
            ? await _store.read(PinStorageKeys.legacyPinHash)
            : null;
        if (stored == null && legacy == null) {
          return const PinVerifyResult(PinVerifyStatus.noPin);
        }

        final bool ok;
        if (stored != null) {
          ok = await _checkV2(pin, stored);
        } else {
          ok = constantTimeEquals(
              utf8.encode(legacyHash(pin)), utf8.encode(legacy!.toLowerCase()));
          if (ok) {
            // Migrasi: tulis format baru dulu, baru hapus yang lama.
            await _writeNewHash(pin);
            await _store.delete(PinStorageKeys.legacyPinHash);
          }
        }

        if (ok) {
          await _resetFailures();
          return const PinVerifyResult(PinVerifyStatus.ok);
        }

        final failed = lock.failedAttempts + 1;
        if (failed >= PinService.maxAttempts) {
          final until = _now().add(PinService.lockDuration);
          await _store.write(PinStorageKeys.lockedUntil,
              until.millisecondsSinceEpoch.toString());
          await _store.write(PinStorageKeys.failedAttempts, '0');
          return PinVerifyResult(PinVerifyStatus.locked, lockedUntil: until);
        }
        await _store.write(PinStorageKeys.failedAttempts, failed.toString());
        return PinVerifyResult(PinVerifyStatus.wrong,
            attemptsLeft: PinService.maxAttempts - failed);
      });

  @override
  Future<PinLockState> lockState() => _serial(_readLock);

  @override
  Future<void> resetFailures() => _serial(_resetFailures);

  @override
  Future<void> clear() => _serial(() async {
        await _store.delete(PinStorageKeys.pin);
        await _store.delete(PinStorageKeys.legacyPinHash);
        await _store.delete(PinStorageKeys.legacyBioEnabled);
        await _resetFailures();
      });

  // ─── Internal ──────────────────────────────────────────────────────────

  Future<void> _resetFailures() async {
    await _store.delete(PinStorageKeys.failedAttempts);
    await _store.delete(PinStorageKeys.lockedUntil);
  }

  Future<PinLockState> _readLock() async {
    final failed =
        int.tryParse(await _store.read(PinStorageKeys.failedAttempts) ?? '') ?? 0;
    final untilMs =
        int.tryParse(await _store.read(PinStorageKeys.lockedUntil) ?? '');
    if (untilMs == null) return PinLockState(failedAttempts: failed);

    final now = _now();
    var until = DateTime.fromMillisecondsSinceEpoch(untilMs);
    if (!until.isAfter(now)) {
      // Kunci sudah lewat → mulai hitungan baru.
      await _store.delete(PinStorageKeys.lockedUntil);
      return PinLockState(failedAttempts: failed);
    }
    // Jam HP dimundurkan: jangan sampai terkunci lebih lama dari semestinya.
    final maxUntil = now.add(PinService.lockDuration);
    if (until.isAfter(maxUntil)) {
      until = maxUntil;
      await _store.write(
          PinStorageKeys.lockedUntil, until.millisecondsSinceEpoch.toString());
    }
    return PinLockState(failedAttempts: failed, lockedUntil: until);
  }

  Future<void> _writeNewHash(String pin) async {
    final salt = Uint8List.fromList(
        List.generate(saltLength, (_) => _random.nextInt(256)));
    final iterations = _fixedIterations ?? await _calibrate();
    final hash = await _derive(KdfRequest(pin, salt, iterations));
    await _store.write(PinStorageKeys.pin,
        encodeV2(iterations: iterations, salt: salt, hash: hash));
  }

  Future<bool> _checkV2(String pin, String stored) async {
    final parsed = decodeV2(stored);
    if (parsed == null) return false; // format rusak → anggap salah
    final hash = await _derive(KdfRequest(pin, parsed.salt, parsed.iterations));
    return constantTimeEquals(hash, parsed.hash);
  }

  Future<Uint8List> _derive(KdfRequest req) =>
      useIsolate ? compute(deriveKey, req) : Future.value(deriveKey(req));

  Future<int> _calibrate() async {
    final perIteration = useIsolate
        ? await compute(measureMicrosPer1000, 0)
        : measureMicrosPer1000(0);
    return iterationsFor(perIteration);
  }

  // ─── Helper publik (dipakai test) ──────────────────────────────────────

  static bool isValidPin(String pin) =>
      pin.length == PinService.pinLength && RegExp(r'^\d+$').hasMatch(pin);

  /// Hash format starter lama.
  static String legacyHash(String pin) =>
      sha256.convert(utf8.encode('dompetku:$pin')).toString();

  /// Iterasi yang menghasilkan ±[targetDuration], dibulatkan ke 1000.
  static int iterationsFor(int microsPer1000) {
    if (microsPer1000 <= 0) return maxIterations;
    final raw = targetDuration.inMicroseconds * 1000 ~/ microsPer1000;
    final rounded = raw ~/ 1000 * 1000;
    return rounded.clamp(minIterations, maxIterations);
  }

  static String encodeV2(
          {required int iterations,
          required List<int> salt,
          required List<int> hash}) =>
      '$formatVersion\$$iterations\$${base64Encode(salt)}\$${base64Encode(hash)}';

  static ({int iterations, Uint8List salt, Uint8List hash})? decodeV2(
      String value) {
    final parts = value.split(r'$');
    if (parts.length != 4 || parts[0] != formatVersion) return null;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1) return null;
    try {
      return (
        iterations: iterations,
        salt: base64Decode(parts[2]),
        hash: base64Decode(parts[3]),
      );
    } on FormatException {
      return null;
    }
  }
}

/// Argumen KDF yang dikirim ke isolate.
@immutable
class KdfRequest {
  const KdfRequest(this.pin, this.salt, this.iterations);
  final String pin;
  final Uint8List salt;
  final int iterations;
}

/// Top-level supaya bisa dipanggil `compute`.
Uint8List deriveKey(KdfRequest req) => pbkdf2HmacSha256(
    password: utf8.encode(req.pin), salt: req.salt, iterations: req.iterations);

/// Ukur mikrodetik per 1000 iterasi PBKDF2 di perangkat ini.
int measureMicrosPer1000(int _) {
  const probe = 5000;
  final salt = Uint8List(SecurePinService.saltLength);
  // Pemanasan singkat supaya kode sudah ter-JIT/terpanaskan.
  pbkdf2HmacSha256(password: const [0], salt: salt, iterations: 500);
  final sw = Stopwatch()..start();
  pbkdf2HmacSha256(password: const [0], salt: salt, iterations: probe);
  return sw.elapsedMicroseconds * 1000 ~/ probe;
}

/// Service PIN untuk app; override di test.
final pinServiceProvider =
    Provider<PinService>((ref) => SecurePinService(ref.watch(secureStoreProvider)));
