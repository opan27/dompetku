import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Autentikasi biometrik (sidik jari / wajah) on-device.
abstract interface class BiometricService {
  /// true jika perangkat mendukung DAN ada biometrik yang terdaftar.
  /// Tidak pernah melempar; platform tanpa dukungan → false.
  Future<bool> isAvailable();

  /// Minta sidik jari/wajah (tanpa fallback PIN perangkat).
  /// Batal, gagal, atau error platform → false.
  Future<bool> authenticate({required String reason});
}

/// Implementasi `local_auth`.
class LocalAuthBiometricService implements BiometricService {
  LocalAuthBiometricService([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // Platform tanpa plugin (mis. test/desktop).
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          // Dialog dilanjutkan kalau app sempat ke background.
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

final biometricServiceProvider =
    Provider<BiometricService>((ref) => LocalAuthBiometricService());

/// Perangkat punya biometrik terdaftar (untuk menampilkan sakelar/tombol).
/// `ref.invalidate` setelah app resume kalau user baru mendaftarkan jari.
final biometricAvailableProvider = FutureProvider<bool>(
    (ref) => ref.watch(biometricServiceProvider).isAvailable());
