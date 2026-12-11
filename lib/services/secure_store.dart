import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Penyimpanan rahasia key-value (Keystore Android / Keychain iOS).
///
/// Dibungkus interface supaya service bisa dites dengan versi in-memory.
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);

  /// Hapus semua isi (dipakai "Hapus semua data").
  Future<void> deleteAll();
}

/// Implementasi asli memakai `flutter_secure_storage`.
class FlutterSecureStore implements SecureStore {
  FlutterSecureStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              // EncryptedSharedPreferences (AES di Android Keystore). Data
              // starter lama (mode default) dimigrasi otomatis oleh plugin.
              // iOS sengaja pakai opsi default supaya item Keychain lama
              // (pin_hash starter) tetap ketemu.
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}

/// Override di test dengan store in-memory.
final secureStoreProvider = Provider<SecureStore>((ref) => FlutterSecureStore());
