import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/biometric_preference.dart';

/// Teks umpan balik sakelar "Kunci sidik jari" (dipakai juga di test).
abstract final class BioToggleMessages {
  static const enabled = 'Kunci sidik jari aktif! Lain kali tinggal tempel jari.';
  static const failed = 'Sidik jari nggak kebaca. Kunci sidik jari tetap mati.';
  static const unavailable = 'HP ini belum punya sidik jari terdaftar.';
  static const error = 'Waduh, setelannya gagal disimpan. Coba lagi, ya.';
}

/// Sakelar "Kunci sidik jari" di Akun. State = sedang memproses (sakelar
/// dikunci sementara). Menyalakan wajib lolos verifikasi sidik jari
/// ([BiometricPreference.setEnabled]); gagal/batal = tetap mati. Mematikan
/// langsung tersimpan.
class BiometricToggleController extends AutoDisposeNotifier<bool> {
  @override
  bool build() => false;

  /// Mengembalikan pesan untuk snackbar, atau null kalau tidak perlu.
  Future<String?> toggle(bool on) async {
    if (state) return null;
    state = true;
    try {
      final result = await ref.read(biometricPreferenceProvider).setEnabled(on);
      return switch (result) {
        BiometricToggleResult.enabled => BioToggleMessages.enabled,
        BiometricToggleResult.disabled => null,
        BiometricToggleResult.failed => BioToggleMessages.failed,
        BiometricToggleResult.unavailable => BioToggleMessages.unavailable,
      };
    } catch (_) {
      return BioToggleMessages.error;
    } finally {
      state = false;
    }
  }
}

final biometricToggleControllerProvider =
    NotifierProvider.autoDispose<BiometricToggleController, bool>(BiometricToggleController.new);
