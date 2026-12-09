import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../services/biometric_preference.dart';
import '../../../services/biometric_service.dart';
import '../biometric_toggle_controller.dart';

/// Baris "Kunci sidik jari" + sakelar. Hanya tampil kalau HP punya sidik jari
/// terdaftar (atau masih aktif dari dulu, supaya tetap bisa dimatikan).
class BiometricToggleRow extends ConsumerWidget {
  const BiometricToggleRow({super.key});

  /// Apakah baris perlu ditampilkan (dipakai layar untuk menyusun grup).
  static bool visible(WidgetRef ref) =>
      (ref.watch(biometricAvailableProvider).valueOrNull ?? false) ||
      (ref.watch(biometricEnabledProvider).valueOrNull ?? false);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = ref.watch(biometricAvailableProvider).valueOrNull ?? false;
    final on = ref.watch(biometricEnabledProvider).valueOrNull ?? false;
    final busy = ref.watch(biometricToggleControllerProvider);
    // Tidak tersedia → hanya boleh dimatikan.
    final canChange = !busy && (available || on);

    Future<void> change(bool value) async {
      final messenger = ScaffoldMessenger.of(context);
      final text = await ref.read(biometricToggleControllerProvider.notifier).toggle(value);
      if (text == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(text, style: AppText.labelHeavy.copyWith(color: AppColors.surface)),
          duration: AppDuration.snack,
          behavior: SnackBarBehavior.floating,
        ));
    }

    return BrutalMenuRow(
      icon: BrutalIcons.fingerprint,
      iconColor: AppColors.lilac,
      label: 'Kunci sidik jari',
      sub: available ? 'Buka aplikasi pakai sidik jari' : BioToggleMessages.unavailable,
      trailing: BrutalToggle(
        value: on,
        semanticLabel: 'Kunci sidik jari',
        onChanged: canChange ? change : null,
      ),
    );
  }
}
