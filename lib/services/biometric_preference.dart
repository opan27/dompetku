import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import 'biometric_service.dart';

/// Hasil [BiometricPreference.setEnabled].
enum BiometricToggleResult {
  /// Sudah aktif (setelah verifikasi sidik jari berhasil).
  enabled,

  /// Sudah dimatikan.
  disabled,

  /// Perangkat tidak mendukung / belum ada sidik jari terdaftar. Tidak diubah.
  unavailable,

  /// User batal atau sidik jari gagal. Tidak diubah.
  failed,
}

/// Preferensi "Buka pakai sidik jari" di tabel `settings`
/// ([SettingKeys.bioEnabled]). Default **false** — hanya aktif setelah user
/// sendiri menyalakan & lulus verifikasi sidik jari.
class BiometricPreference {
  BiometricPreference(this._settings, this._biometric);

  final SettingsRepository _settings;
  final BiometricService _biometric;

  static const enableReason = 'Tempel jari buat ngaktifin kunci sidik jari';
  static const unlockReason = 'Buka Dompetku';

  /// Nilai tersimpan (null/belum pernah diset → false).
  Future<bool> isEnabled() async =>
      await _settings.getBool(SettingKeys.bioEnabled) ?? false;

  Stream<bool> watchEnabled() =>
      _settings.watchBool(SettingKeys.bioEnabled).map((v) => v ?? false);

  /// Menyalakan WAJIB lolos [BiometricService.authenticate]; mematikan
  /// langsung tersimpan.
  Future<BiometricToggleResult> setEnabled(bool enabled,
      {String reason = enableReason}) async {
    if (!enabled) {
      await _settings.setBool(SettingKeys.bioEnabled, false);
      return BiometricToggleResult.disabled;
    }
    if (!await _biometric.isAvailable()) {
      return BiometricToggleResult.unavailable;
    }
    if (!await _biometric.authenticate(reason: reason)) {
      return BiometricToggleResult.failed;
    }
    await _settings.setBool(SettingKeys.bioEnabled, true);
    return BiometricToggleResult.enabled;
  }

  /// Layar buka kunci: minta sidik jari otomatis hanya jika aktif & tersedia.
  Future<bool> shouldPromptOnUnlock() async =>
      await isEnabled() && await _biometric.isAvailable();

  /// Buka kunci pakai sidik jari. false jika preferensi mati, tidak tersedia,
  /// batal, atau gagal → layar tetap menerima PIN.
  Future<bool> unlock({String reason = unlockReason}) async {
    if (!await shouldPromptOnUnlock()) return false;
    return _biometric.authenticate(reason: reason);
  }
}

final biometricPreferenceProvider = Provider<BiometricPreference>((ref) =>
    BiometricPreference(
        ref.watch(settingsRepositoryProvider), ref.watch(biometricServiceProvider)));

/// Preferensi sidik jari aktif (default false).
final biometricEnabledProvider = StreamProvider<bool>(
    (ref) => ref.watch(biometricPreferenceProvider).watchEnabled());
