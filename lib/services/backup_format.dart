import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'pbkdf2.dart';

/// Jenis kegagalan backup/pulihkan. Pesan ramah ada di [BackupException].
enum BackupError {
  /// File bukan backup Dompetku (atau bukan SQLite sama sekali).
  notBackup,

  /// File backup rusak (checksum/isi tidak cocok, SQLite tidak utuh).
  corrupted,

  /// Backup dari versi app yang lebih baru (format atau skema DB).
  newerVersion,

  /// Backup terkunci password tapi password belum diisi.
  passwordRequired,

  /// Password salah.
  wrongPassword,

  /// Enkripsi password belum tersedia di versi app ini.
  encryptionUnavailable,

  /// Gagal baca/tulis file.
  io,

  /// Gagal mengganti data; data lama sudah dikembalikan.
  restoreFailed,
}

/// Error backup/pulihkan dengan pesan Bahasa Indonesia santai untuk UI.
class BackupException implements Exception {
  BackupException(this.error, [String? message, this.cause])
      : message = message ?? defaultMessage(error);

  final BackupError error;
  final String message;

  /// Penyebab teknis (untuk log/debug), tidak ditampilkan ke user.
  final Object? cause;

  static String defaultMessage(BackupError error) => switch (error) {
        BackupError.notBackup =>
          'Hmm, file ini bukan backup Dompetku. Coba pilih file lain ya.',
        BackupError.corrupted =>
          'File backup-nya rusak atau nggak lengkap. Coba pakai backup lain.',
        BackupError.newerVersion =>
          'Backup ini dari Dompetku versi lebih baru. Update aplikasinya dulu ya.',
        BackupError.passwordRequired =>
          'Backup ini dikunci password. Masukin password-nya dulu ya.',
        BackupError.wrongPassword =>
          'Password-nya salah. Coba ingat-ingat lagi ya.',
        BackupError.encryptionUnavailable =>
          'Backup pakai password belum bisa di versi ini.',
        BackupError.io =>
          'Gagal baca/tulis file. Cek ruang penyimpanan HP-mu ya.',
        BackupError.restoreFailed =>
          'Gagal memulihkan data. Tenang, data lamamu masih utuh.',
      };

  @override
  String toString() => 'BackupException($error: $message${cause == null ? '' : ', $cause'})';
}

/// Parameter KDF (PBKDF2-HMAC-SHA256) di header backup terenkripsi.
@immutable
class BackupKdfParams {
  const BackupKdfParams({required this.iterations, required this.salt});

  static const algorithm = 'pbkdf2-hmac-sha256';
  static const keyLength = 32;

  /// Batas atas saat membaca, supaya file iseng tidak bikin HP "hang".
  static const maxIterations = 5000000;

  final int iterations;
  final Uint8List salt;

  Map<String, Object?> toJson() =>
      {'alg': algorithm, 'iterations': iterations, 'salt': base64Encode(salt)};

  static BackupKdfParams? fromJson(Object? json) {
    if (json is! Map) return null;
    final iterations = json['iterations'];
    final salt = json['salt'];
    if (json['alg'] != algorithm || iterations is! int || salt is! String) return null;
    if (iterations < 1 || iterations > maxIterations) return null;
    try {
      return BackupKdfParams(iterations: iterations, salt: base64Decode(salt));
    } on FormatException {
      return null;
    }
  }
}

/// Header JSON file backup.
@immutable
class BackupHeader {
  const BackupHeader({
    required this.createdAt,
    required this.schemaVersion,
    required this.payloadSize,
    this.kdf,
    this.cipherAlgorithm,
    this.nonce,
  });

  static const appId = 'dompetku';

  /// Waktu dibuat (lokal, tanpa zona; cukup untuk ditampilkan).
  final DateTime createdAt;

  /// `PRAGMA user_version` DB di dalam backup.
  final int schemaVersion;

  /// Ukuran file SQLite asli (sebelum enkripsi), byte.
  final int payloadSize;

  final BackupKdfParams? kdf;
  final String? cipherAlgorithm;
  final Uint8List? nonce;

  bool get encrypted => kdf != null;

  Map<String, Object?> toJson() => {
        'app': appId,
        'createdAt': createdAt.toIso8601String(),
        'schemaVersion': schemaVersion,
        'payloadSize': payloadSize,
        'encrypted': encrypted,
        if (kdf != null) 'kdf': kdf!.toJson(),
        if (cipherAlgorithm != null)
          'cipher': {'alg': cipherAlgorithm, 'nonce': base64Encode(nonce ?? Uint8List(0))},
      };

  /// null = header tidak valid.
  static BackupHeader? fromJson(Object? json) {
    if (json is! Map || json['app'] != appId) return null;
    final createdAt = DateTime.tryParse('${json['createdAt']}');
    final schemaVersion = json['schemaVersion'];
    final payloadSize = json['payloadSize'];
    final encrypted = json['encrypted'];
    if (createdAt == null || schemaVersion is! int || payloadSize is! int || encrypted is! bool) {
      return null;
    }
    if (!encrypted) {
      return BackupHeader(createdAt: createdAt, schemaVersion: schemaVersion, payloadSize: payloadSize);
    }
    final kdf = BackupKdfParams.fromJson(json['kdf']);
    final cipher = json['cipher'];
    if (kdf == null || cipher is! Map || cipher['alg'] is! String || cipher['nonce'] is! String) {
      return null;
    }
    try {
      return BackupHeader(
        createdAt: createdAt,
        schemaVersion: schemaVersion,
        payloadSize: payloadSize,
        kdf: kdf,
        cipherAlgorithm: cipher['alg'] as String,
        nonce: base64Decode(cipher['nonce'] as String),
      );
    } on FormatException {
      return null;
    }
  }
}

/// Hasil parse file backup (belum didekripsi).
@immutable
class ParsedBackup {
  const ParsedBackup({required this.header, required this.prefix, required this.payload, this.rawSqlite = false});

  final BackupHeader header;

  /// Byte magic + versi + panjang header + header JSON (dipakai sebagai AAD).
  final Uint8List prefix;

  /// SQLite polos atau ciphertext.
  final Uint8List payload;

  /// File `.sqlite` mentah (tanpa bungkus Dompetku).
  final bool rawSqlite;
}

/// Format file backup Dompetku v1 (semua angka big-endian):
///
/// ```
/// offset  ukuran  isi
/// 0       8       magic ASCII "DOMPIBAK"
/// 8       2       versi format (u16) = 1
/// 10      4       panjang header N (u32)
/// 14      N       header JSON UTF-8 (lihat [BackupHeader.toJson])
/// 14+N    ...     payload: file SQLite polos, atau ciphertext
///                 (AAD = byte 0..14+N) bila header.encrypted
/// akhir-32 32     SHA-256 semua byte sebelumnya (deteksi file rusak)
/// ```
///
/// Ekstensi file: `.dompetku`. File `.sqlite` mentah juga diterima saat
/// pulihkan (dicek isinya sama ketatnya).
abstract final class BackupFormat {
  static const magic = [0x44, 0x4F, 0x4D, 0x50, 0x49, 0x42, 0x41, 0x4B]; // DOMPIBAK
  static const version = 1;
  static const extension = 'dompetku';
  static const mimeType = 'application/octet-stream';
  static const checksumLength = 32;
  static const fixedPrefixLength = 14;
  static const maxHeaderLength = 64 * 1024;

  /// "SQLite format 3\0".
  static const sqliteMagic = [
    0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66, //
    0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00,
  ];

  static bool _startsWith(List<int> bytes, List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) return false;
    }
    return true;
  }

  static bool isSqlite(List<int> bytes) => bytes.length >= 100 && _startsWith(bytes, sqliteMagic);

  /// `PRAGMA user_version` dibaca langsung dari header file SQLite
  /// (offset 60, u32 big-endian). null jika bukan SQLite.
  static int? sqliteUserVersion(Uint8List bytes) {
    if (!isSqlite(bytes)) return null;
    return ByteData.sublistView(bytes, 60, 64).getUint32(0);
  }

  /// Byte awal (magic … header JSON) — juga AAD untuk enkripsi.
  static Uint8List encodePrefix(BackupHeader header) {
    final json = utf8.encode(jsonEncode(header.toJson()));
    final out = Uint8List(fixedPrefixLength + json.length)..setAll(0, magic);
    ByteData.sublistView(out)
      ..setUint16(8, version)
      ..setUint32(10, json.length);
    out.setAll(fixedPrefixLength, json);
    return out;
  }

  /// Rangkai file lengkap: prefix + payload + SHA-256.
  static Uint8List assemble(Uint8List prefix, Uint8List payload) {
    final body = Uint8List(prefix.length + payload.length + checksumLength)
      ..setAll(0, prefix)
      ..setAll(prefix.length, payload);
    final digest = sha256.convert(Uint8List.sublistView(body, 0, prefix.length + payload.length)).bytes;
    body.setAll(prefix.length + payload.length, digest);
    return body;
  }

  /// Baca & validasi bungkus file (magic, versi, checksum, header).
  /// Melempar [BackupException]. Payload belum didekripsi/dicek isinya.
  static ParsedBackup parse(Uint8List bytes) {
    if (!_startsWith(bytes, magic)) {
      if (isSqlite(bytes)) {
        final v = sqliteUserVersion(bytes)!;
        return ParsedBackup(
          header: BackupHeader(createdAt: DateTime(0), schemaVersion: v, payloadSize: bytes.length),
          prefix: Uint8List(0),
          payload: bytes,
          rawSqlite: true,
        );
      }
      throw BackupException(BackupError.notBackup);
    }
    if (bytes.length < fixedPrefixLength + checksumLength) {
      throw BackupException(BackupError.corrupted);
    }
    final data = ByteData.sublistView(bytes);
    if (data.getUint16(8) > version) throw BackupException(BackupError.newerVersion);
    final headerLength = data.getUint32(10);
    final payloadStart = fixedPrefixLength + headerLength;
    if (headerLength > maxHeaderLength || payloadStart > bytes.length - checksumLength) {
      throw BackupException(BackupError.corrupted);
    }
    final bodyEnd = bytes.length - checksumLength;
    final digest = sha256.convert(Uint8List.sublistView(bytes, 0, bodyEnd)).bytes;
    if (!constantTimeEquals(digest, Uint8List.sublistView(bytes, bodyEnd))) {
      throw BackupException(BackupError.corrupted);
    }
    final BackupHeader? header;
    try {
      header = BackupHeader.fromJson(jsonDecode(utf8.decode(Uint8List.sublistView(bytes, fixedPrefixLength, payloadStart))));
    } on FormatException catch (e) {
      throw BackupException(BackupError.corrupted, null, e);
    }
    if (header == null) throw BackupException(BackupError.corrupted);
    return ParsedBackup(
      header: header,
      prefix: Uint8List.sublistView(bytes, 0, payloadStart),
      payload: Uint8List.sublistView(bytes, payloadStart, bodyEnd),
    );
  }
}
