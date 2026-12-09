import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'widgets/biometric_toggle_row.dart';

/// Akun (sementara): menu ke layar kelola data + sakelar kunci sidik jari.
/// Layar lengkap (sakelar lain, profil, ubah PIN) menyusul di T-36.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open(String path) => context.push(path);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            const Row(
              children: [
                Expanded(child: BrutalScreenHeader(title: 'Akun', showBack: false)),
                DompiMascot(mood: DompiMood.happy, size: AppSize.dompiSmall),
              ],
            ),
            const SizedBox(height: AppSpace.section),
            BrutalMenuGroup(
              title: 'KELOLA',
              children: [
                BrutalMenuRow(
                  icon: BrutalIcons.wallet,
                  iconColor: AppColors.sky,
                  label: 'Dompet',
                  sub: 'Atur dompet & saldo awal',
                  onTap: () => open(AppRoutes.wallets),
                ),
                BrutalMenuRow(
                  icon: BrutalIcons.grid,
                  iconColor: AppColors.butter,
                  label: 'Kategori',
                  sub: 'Tambah, ubah, urutkan',
                  onTap: () => open(AppRoutes.categories),
                ),
                BrutalMenuRow(
                  icon: BrutalIcons.history,
                  iconColor: AppColors.peach,
                  label: 'Riwayat',
                  sub: 'Semua transaksimu',
                  onTap: () => open(AppRoutes.history),
                ),
              ],
            ),
            if (BiometricToggleRow.visible(ref)) ...[
              const SizedBox(height: AppSpace.section),
              const BrutalMenuGroup(title: 'KEAMANAN', children: [BiometricToggleRow()]),
            ],
            const SizedBox(height: AppSpace.section),
            BrutalMenuGroup(
              title: 'DATA',
              children: [
                BrutalMenuRow(
                  icon: BrutalIcons.backup,
                  iconColor: AppColors.mint,
                  label: 'Backup & pulihkan',
                  sub: 'Simpan data ke file, tanpa internet',
                  onTap: () => open(AppRoutes.backup),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
