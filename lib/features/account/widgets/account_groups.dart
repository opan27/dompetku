import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_router.dart';
import '../../../core/app_flavor.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../../auto_capture/auto_capture_controller.dart' show autoCaptureOnProvider, autoCaptureSupportedProvider;
import '../../bills/widgets/reminder_toggle_row.dart';
import '../account_controller.dart';
import 'biometric_toggle_row.dart';
import 'budget_period_sheet.dart';
import 'wipe_data_sheet.dart';

/// Grup KELOLA: dompet & riwayat transaksi.
class ManageGroup extends StatelessWidget {
  const ManageGroup({super.key});

  @override
  Widget build(BuildContext context) => BrutalMenuGroup(
        title: 'KELOLA',
        children: [
          BrutalMenuRow(
            icon: BrutalIcons.wallet,
            iconColor: AppColors.sky,
            label: 'Dompet',
            sub: 'Atur dompet & saldo awal',
            onTap: () => context.push(AppRoutes.wallets),
          ),
          BrutalMenuRow(
            icon: BrutalIcons.history,
            iconColor: AppColors.peach,
            label: 'Riwayat',
            sub: 'Semua transaksimu',
            onTap: () => context.push(AppRoutes.history),
          ),
        ],
      );
}

/// Grup OTOMATIS: catat otomatis (Android & flavor full saja), pengingat
/// tagihan, periode budget.
class AutomationGroup extends ConsumerWidget {
  const AutomationGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Lite: pembaca notifikasi tidak ikut dibangun → menu disembunyikan.
    final supported = ref.watch(appFlavorProvider).hasNotificationListener && ref.watch(autoCaptureSupportedProvider);
    final autoOn = supported && ref.watch(autoCaptureOnProvider);
    final period = ref.watch(budgetPeriodSettingsProvider).valueOrNull ?? BudgetPeriodSettings.defaults;
    return BrutalMenuGroup(
      title: 'OTOMATIS',
      children: [
        if (supported)
          BrutalMenuRow(
            icon: BrutalIcons.bolt,
            iconColor: AppColors.yellow,
            label: 'Catat otomatis',
            sub: autoOn ? 'Nyala · dari notif m-banking & e-wallet' : 'Dari notif m-banking & e-wallet',
            onTap: () => context.push(AppRoutes.autoCapture),
          ),
        const ReminderToggleRow(),
        BrutalMenuRow(
          key: const Key('account-period'),
          icon: BrutalIcons.calendar,
          iconColor: AppColors.mint,
          label: 'Periode budget',
          sub: budgetPeriodSummary(period),
          onTap: () => openBudgetPeriodSheet(context, period),
        ),
      ],
    );
  }
}

/// Grup KEAMANAN & TAMPILAN: sidik jari (kalau ada), ubah PIN, mode gelap
/// (segera hadir).
class SecurityGroup extends ConsumerWidget {
  const SecurityGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => BrutalMenuGroup(
        title: 'KEAMANAN & TAMPILAN',
        children: [
          if (BiometricToggleRow.visible(ref)) const BiometricToggleRow(),
          BrutalMenuRow(
            key: const Key('account-change-pin'),
            icon: BrutalIcons.lock,
            iconColor: AppColors.lilac,
            label: 'Ubah PIN',
            sub: '6 digit',
            onTap: () => _changePin(context),
          ),
          const _SoonRow(icon: BrutalIcons.moon, color: AppColors.sky, label: 'Mode gelap', sub: 'Ikuti tema HP'),
        ],
      );
}

/// Buka Ubah PIN; berhasil → snackbar.
Future<void> _changePin(BuildContext context) async {
  final message = await context.push<String>(AppRoutes.changePin);
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Grup DATA: backup, export, kategori, tagihan rutin, utang & piutang,
/// hapus semua data.
class DataGroup extends ConsumerWidget {
  const DataGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).valueOrNull?.length;
    void open(String path) => context.push(path);
    return BrutalMenuGroup(
      title: 'DATA',
      children: [
        BrutalMenuRow(
          icon: BrutalIcons.backup,
          iconColor: AppColors.mint,
          label: 'Backup & pulihkan',
          sub: 'Simpan data ke file, tanpa internet',
          onTap: () => open(AppRoutes.backup),
        ),
        BrutalMenuRow(
          icon: BrutalIcons.download,
          iconColor: AppColors.mint,
          label: 'Export Excel / PDF',
          sub: 'Laporan per rentang tanggal',
          onTap: () => open(AppRoutes.export),
        ),
        BrutalMenuRow(
          icon: BrutalIcons.grid,
          iconColor: AppColors.butter,
          label: 'Kelola kategori',
          sub: categories == null ? 'Tambah, ubah, urutkan' : '$categories kategori',
          onTap: () => open(AppRoutes.categories),
        ),
        BrutalMenuRow(
          icon: BrutalIcons.bill,
          iconColor: AppColors.peach,
          label: 'Tagihan rutin',
          sub: 'Kos, listrik, langganan',
          onTap: () => open(AppRoutes.bills),
        ),
        BrutalMenuRow(
          icon: BrutalIcons.people,
          iconColor: AppColors.lilac,
          label: 'Utang & piutang',
          sub: 'Catat & ingatkan pinjaman',
          onTap: () => open(AppRoutes.debts),
        ),
        BrutalMenuRow(
          key: const Key('account-wipe'),
          icon: BrutalIcons.trash,
          iconColor: AppColors.peach,
          label: 'Hapus semua data',
          sub: 'Mulai dari nol, nggak bisa dibatalkan',
          onTap: () => openWipeDataSheet(context),
        ),
      ],
    );
  }
}

/// Baris fitur yang belum jadi: tidak bisa diketuk, chip "SEGERA".
class _SoonRow extends StatelessWidget {
  const _SoonRow({required this.icon, required this.color, required this.label, required this.sub});

  final BrutalIcons icon;
  final Color color;
  final String label;
  final String sub;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: '$label, segera hadir',
        excludeSemantics: true,
        child: BrutalMenuRow(
          icon: icon,
          iconColor: color,
          label: label,
          sub: sub,
          trailing: const BrutalChip(label: 'SEGERA', color: AppColors.bg),
        ),
      );
}
