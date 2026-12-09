import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pbkdf2.dart';

/// Dilempar [BackupCipher.decrypt] saat tag autentikasi tidak cocok
/// (password salah atau ciphertext diubah).
class BackupCipherAuthException implements Exception {
  const BackupCipherAuthException();

  @override
  String toString() => 'BackupCipherAuthException';
}

/// Cipher simetris terautentikasi (AEAD) untuk backup berpassword.
///
/// Kunci 32 byte diturunkan dari password dengan PBKDF2 ([deriveBackupKey]).
/// Implementasi app: [AesGcmBackupCipher].
abstract interface class BackupCipher {
  /// false = enkripsi password disembunyikan/dinonaktifkan di UI.
  bool get isAvailable;

  /// Nama algoritma yang ditulis ke header, mis. `aes-256-gcm`.
  String get algorithm;

  /// Panjang nonce (byte) yang dibuat acak per backup.
  int get nonceLength;

  /// Hasil = ciphertext + tag (format bebas, asal [decrypt] bisa membaca).
  Future<Uint8List> encrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List plaintext,
    required Uint8List aad,
  });

  /// Melempar [BackupCipherAuthException] jika tag tidak cocok.
  Future<Uint8List> decrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List ciphertext,
    required Uint8List aad,
  });
}

/// Cipher kosong (enkripsi tidak tersedia): default [FileBackupService] &
/// test. UI menonaktifkan sakelar password.
class UnavailableBackupCipher implements BackupCipher {
  const UnavailableBackupCipher();

  static const _reason = 'Enkripsi backup tidak tersedia.';

  @override
  bool get isAvailable => false;

  @override
  String get algorithm => 'none';

  @override
  int get nonceLength => 0;

  @override
  Future<Uint8List> encrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List plaintext,
    required Uint8List aad,
  }) =>
      throw UnsupportedError(_reason);

  @override
  Future<Uint8List> decrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List ciphertext,
    required Uint8List aad,
  }) =>
      throw UnsupportedError(_reason);
}

/// AES-256-GCM dari package `cryptography` (implementasi Dart murni, tanpa
/// plugin native & tanpa jaringan). Keluaran = ciphertext ‖ MAC 16 byte.
class AesGcmBackupCipher implements BackupCipher {
  /// [useIsolate] = jalankan di isolate lain (`compute`) supaya UI tidak
  /// patah-patah saat DB besar; matikan di test bila perlu.
  const AesGcmBackupCipher({this.useIsolate = true});

  final bool useIsolate;

  static const keyLength = 32;
  static const macLength = 16;

  @override
  bool get isAvailable => true;

  @override
  String get algorithm => 'aes-256-gcm';

  @override
  int get nonceLength => 12;

  void _check(Uint8List key, Uint8List nonce) {
    if (key.length != keyLength) throw ArgumentError.value(key.length, 'key.length', 'harus $keyLength');
    if (nonce.length != nonceLength) throw ArgumentError.value(nonce.length, 'nonce.length', 'harus $nonceLength');
  }

  @override
  Future<Uint8List> encrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List plaintext,
    required Uint8List aad,
  }) {
    _check(key, nonce);
    final job = AesGcmJob(key: key, nonce: nonce, data: plaintext, aad: aad);
    return useIsolate ? compute(aesGcmEncryptJob, job) : aesGcmEncryptJob(job);
  }

  @override
  Future<Uint8List> decrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List ciphertext,
    required Uint8List aad,
  }) async {
    _check(key, nonce);
    if (ciphertext.length < macLength) throw const BackupCipherAuthException();
    final job = AesGcmJob(key: key, nonce: nonce, data: ciphertext, aad: aad);
    final result = useIsolate ? await compute(aesGcmDecryptJob, job) : await aesGcmDecryptJob(job);
    // Exception kustom tidak dilempar lintas isolate → null = tag salah.
    if (result == null) throw const BackupCipherAuthException();
    return result;
  }
}

/// Argumen AES-GCM (dikirim ke isolate lewat `compute`).
@immutable
class AesGcmJob {
  const AesGcmJob({required this.key, required this.nonce, required this.data, required this.aad});
  final Uint8List key;
  final Uint8List nonce;
  final Uint8List data;
  final Uint8List aad;
}

// Tanpa cryptography_flutter, `AesGcm.with256bits()` = DartAesGcm (Dart murni).
AesGcm _aesGcm() => AesGcm.with256bits();

/// Top-level untuk `compute`. Hasil = ciphertext ‖ MAC.
Future<Uint8List> aesGcmEncryptJob(AesGcmJob job) async {
  final box = await _aesGcm().encrypt(job.data, secretKey: SecretKey(job.key), nonce: job.nonce, aad: job.aad);
  final out = Uint8List(box.cipherText.length + box.mac.bytes.length)
    ..setAll(0, box.cipherText)
    ..setAll(box.cipherText.length, box.mac.bytes);
  return out;
}

/// Top-level untuk `compute`. null = MAC tidak cocok (password salah/data diubah).
Future<Uint8List?> aesGcmDecryptJob(AesGcmJob job) async {
  final split = job.data.length - AesGcmBackupCipher.macLength;
  final box = SecretBox(
    Uint8List.sublistView(job.data, 0, split),
    nonce: job.nonce,
    mac: Mac(Uint8List.sublistView(job.data, split)),
  );
  try {
    final plain = await _aesGcm().decrypt(box, secretKey: SecretKey(job.key), aad: job.aad);
    return plain is Uint8List ? plain : Uint8List.fromList(plain);
  } on SecretBoxAuthenticationError {
    return null;
  }
}

/// Argumen KDF backup (dikirim ke isolate lewat `compute`).
@immutable
class BackupKdfRequest {
  const BackupKdfRequest(this.password, this.salt, this.iterations);
  final List<int> password;
  final Uint8List salt;
  final int iterations;
}

/// Top-level supaya bisa dipanggil `compute`. Kunci 32 byte.
Uint8List deriveBackupKey(BackupKdfRequest req) =>
    pbkdf2HmacSha256(password: req.password, salt: req.salt, iterations: req.iterations);

/// Cipher backup untuk app; override di test.
final backupCipherProvider = Provider<BackupCipher>((ref) => const AesGcmBackupCipher());
