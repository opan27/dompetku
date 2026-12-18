// Pengganti in-memory untuk test service.
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/services/backup_cipher.dart';
import 'package:dompetku/services/backup_gateways.dart';
import 'package:dompetku/services/backup_service.dart';
import 'package:dompetku/services/biometric_service.dart';
import 'package:dompetku/services/pbkdf2.dart';
import 'package:dompetku/services/secure_store.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';

class InMemorySecureStore implements SecureStore {
  InMemorySecureStore([Map<String, String>? initial])
      : values = {...?initial};

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> deleteAll() async => values.clear();
}

class FakeBiometricService implements BiometricService {
  FakeBiometricService({this.available = true, this.authResult = true});

  bool available;
  bool authResult;
  int authCalls = 0;
  String? lastReason;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate({required String reason}) async {
    authCalls++;
    lastReason = reason;
    return authResult;
  }
}

// ─── Backup ──────────────────────────────────────────────────────────────

/// AEAD palsu KHUSUS TEST (keystream SHA-256 + tag HMAC-SHA256). Bukan untuk
/// produksi; cukup untuk menguji alur password benar/salah & data dirusak.
class FakeAeadCipher implements BackupCipher {
  @override
  bool get isAvailable => true;

  @override
  String get algorithm => 'test-aead';

  @override
  int get nonceLength => 12;

  Uint8List _xor(Uint8List key, Uint8List nonce, Uint8List data) {
    final out = Uint8List(data.length);
    for (var block = 0; block * 32 < data.length; block++) {
      final ks = sha256.convert([...key, ...nonce, block >> 8 & 0xff, block & 0xff]).bytes;
      for (var i = 0; i < 32 && block * 32 + i < data.length; i++) {
        out[block * 32 + i] = data[block * 32 + i] ^ ks[i];
      }
    }
    return out;
  }

  List<int> _tag(Uint8List key, Uint8List nonce, Uint8List aad, Uint8List ct) =>
      Hmac(sha256, key).convert([...nonce, ...aad, ...ct]).bytes;

  @override
  Future<Uint8List> encrypt(
      {required Uint8List key, required Uint8List nonce, required Uint8List plaintext, required Uint8List aad}) async {
    final ct = _xor(key, nonce, plaintext);
    return Uint8List.fromList([...ct, ..._tag(key, nonce, aad, ct)]);
  }

  @override
  Future<Uint8List> decrypt(
      {required Uint8List key, required Uint8List nonce, required Uint8List ciphertext, required Uint8List aad}) async {
    if (ciphertext.length < 32) throw const BackupCipherAuthException();
    final ct = Uint8List.sublistView(ciphertext, 0, ciphertext.length - 32);
    final tag = Uint8List.sublistView(ciphertext, ciphertext.length - 32);
    if (!constantTimeEquals(_tag(key, nonce, aad, ct), tag)) throw const BackupCipherAuthException();
    return _xor(key, nonce, ct);
  }
}

class FakeShareGateway implements ShareGateway {
  FakeShareGateway({this.isAvailable = true, this.outcome = ShareOutcome.shared});

  @override
  bool isAvailable;
  ShareOutcome outcome;
  final shared = <String>[];

  @override
  Future<ShareOutcome> shareFile(String path, {required String mimeType, String? subject, String? text}) async {
    shared.add(path);
    return outcome;
  }
}

class FakeFilePickerGateway implements FilePickerGateway {
  FakeFilePickerGateway({this.isAvailable = true, this.path});

  @override
  bool isAvailable;
  String? path;
  int calls = 0;

  @override
  Future<String?> pickFile() async {
    calls++;
    return path;
  }
}

/// Host berbasis file di folder sementara (pengganti dbProvider + path_provider).
class FileDbHost implements BackupDatabaseHost {
  FileDbHost(this.root) : _db = _openDb(File('${root.path}/dompetku.sqlite'));

  final Directory root;
  AppDatabase _db;
  int reopenCount = 0;

  static AppDatabase _openDb(File f) =>
      AppDatabase(DatabaseConnection(NativeDatabase(f), closeStreamsSynchronously: true));

  File get file => File('${root.path}/dompetku.sqlite');

  @override
  AppDatabase get current => _db;

  @override
  Future<File> databaseFile() async => file;

  @override
  Future<Directory> workDirectory() => Directory('${root.path}/work').create(recursive: true);

  @override
  Future<void> closeCurrent() => _db.close();

  @override
  Future<AppDatabase> reopen() async {
    reopenCount++;
    await _db.close();
    return _db = _openDb(file);
  }
}
