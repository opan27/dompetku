import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../auto_capture_controller.dart';
import 'app_icon.dart';
import 'source_sheet.dart';

/// Kartu satu aplikasi sumber: ikon + nama + dompet terpetakan (ketuk →
/// sheet pilih dompet / hapus) dan sakelar aktif.
class SourceCard extends ConsumerWidget {
  const SourceCard({super.key, required this.source});

  final NotifSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = source;
    final wallets = ref.watch(allWalletsProvider).valueOrNull ?? const <WalletWithBalance>[];
    final walletLine = sourceWalletLine(s, wallets);

    final info = Opacity(
      opacity: s.enabled ? 1 : AppMotion.disabledOpacity,
      child: Row(children: [
        AppIcon(packageName: s.packageName, label: s.appLabel),
        const SizedBox(width: AppSpace.xl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.appLabel, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: AppSpace.xxs),
              Text(walletLine,
                  style: s.walletId == null ? AppText.labelHeavy : AppText.meta,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ]),
    );

    void open() => openSourceSheet(context, ref, s);
    return BrutalBox(
      shadow: AppShadow.l,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.lg),
      child: Row(children: [
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            label: '${s.appLabel}, $walletLine',
            hint: 'Ketuk buat pilih dompet atau hapus',
            excludeSemantics: true,
            onTap: open,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: open,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSize.menuRow),
                child: Align(alignment: Alignment.centerLeft, child: info),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        BrutalToggle(
          value: s.enabled,
          semanticLabel: 'Baca notifikasi ${s.appLabel}',
          onChanged: (v) => ref.read(autoCaptureControllerProvider).setSourceEnabled(s.packageName, v),
        ),
      ]),
    );
  }
}
