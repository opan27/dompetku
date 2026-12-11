import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../../services/notif/notif_models.dart' show InstalledApp;
import 'auto_capture_controller.dart';
import 'widgets/app_icon.dart';

/// Pilih aplikasi dari daftar aplikasi terpasang (berikon peluncur), dengan
/// pencarian. List dibangun malas, jadi ikon hanya dimuat untuk baris yang
/// tampil. Pop dengan [InstalledApp] terpilih; aplikasi yang sudah ada di
/// daftar cukup menutup picker (pop tanpa hasil).
class AppPickerScreen extends ConsumerWidget {
  const AppPickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps = ref.watch(filteredAppsProvider);
    final chosen = {for (final s in ref.watch(notifSourcesProvider).valueOrNull ?? const []) s.packageName};
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.screenH, AppSpace.big, AppSpace.screenH, AppSpace.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrutalScreenHeader(title: 'Pilih aplikasi'),
                  const SizedBox(height: AppSpace.xxl),
                  Semantics(
                    textField: true,
                    label: 'Cari aplikasi',
                    child: BrutalTextField(
                      hint: 'Cari myBCA, SeaBank, DANA…',
                      height: AppSize.fieldSearch,
                      textInputAction: TextInputAction.search,
                      prefix: const BrutalIcon(BrutalIcons.search),
                      onChanged: (v) => ref.read(appSearchProvider.notifier).state = v,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: apps.when(
                loading: () => const Center(child: CircularProgressIndicator(color: AppColors.green)),
                error: (_, __) => const _Message('Waduh, daftar aplikasinya gagal dimuat. Coba buka lagi ya.'),
                data: (list) => list.isEmpty
                    ? const _Message('Aplikasinya nggak ketemu. Coba kata lain ya.')
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpace.screenH, AppSpace.xs, AppSpace.screenH, AppSpace.huge),
                        itemCount: list.length,
                        itemBuilder: (_, i) => _AppRow(app: list[i], chosen: chosen.contains(list[i].packageName)),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow({required this.app, required this.chosen});

  final InstalledApp app;
  final bool chosen;

  @override
  Widget build(BuildContext context) {
    // Sudah dipilih → cukup tutup picker, sumbernya tidak ditimpa.
    void pick() => chosen ? Navigator.of(context).pop() : Navigator.of(context).pop(app);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Semantics(
        container: true,
        button: true,
        label: chosen ? '${app.label}, sudah dipilih' : app.label,
        hint: chosen ? 'Ketuk untuk kembali' : null,
        excludeSemantics: true,
        onTap: pick,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: pick,
          child: BrutalBox(
            shadow: AppShadow.s,
            border: AppStroke.medium,
            radius: AppRadius.tile,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl, vertical: AppSpace.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSize.minTouch),
              child: Row(children: [
                AppIcon(packageName: app.packageName, label: app.label),
                const SizedBox(width: AppSpace.xl),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(app.label, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(app.packageName, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (chosen) ...[
                  const SizedBox(width: AppSpace.md),
                  const BrutalChip(label: 'DIPILIH', color: AppColors.mint),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenH),
        child: Align(alignment: Alignment.topCenter, child: Text(text, style: AppText.hint)),
      );
}
