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
/// Implementasi nyata (mis. AES-256-GCM) butuh package crypto simetris yang
/// belum disetujui → sementara [UnavailableBackupCipher].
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

/// Stub: enkripsi password belum tersedia (butuh dependency baru, lihat
/// laporan T-15). UI menonaktifkan sakelar password.
class UnavailableBackupCipher implements BackupCipher {
  const UnavailableBackupCipher();

  static const _reason = 'Enkripsi backup butuh package crypto simetris '
      '(mis. cryptography / pointycastle) yang belum disetujui.';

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
final backupCipherProvider = Provider<BackupCipher>((ref) => const UnavailableBackupCipher());
