import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_router.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../home_controller.dart';

/// "Transaksi terakhir" + "Lihat semua" → Riwayat, kartu putih berisi 5 TxRow
/// (tap = edit). Kosong: Dompi + ajakan mencatat.
class RecentTransactions extends ConsumerWidget {
  const RecentTransactions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(homeRecentProvider);
    final hidden = ref.watch(homeHiddenProvider);
    final items = recent.valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: const Text('Transaksi terakhir', style: AppText.section))),
          if (items != null && items.isNotEmpty)
            BrutalLink(
              label: 'Lihat semua',
              semanticLabel: 'Lihat semua transaksi',
              onTap: () => context.push(AppRoutes.history),
            ),
        ]),
        const SizedBox(height: AppSpace.lg),
        if (recent.hasError && items == null)
          const Text('Waduh, transaksi gagal dimuat. Coba buka lagi ya.', style: AppText.bodyMed)
        else if (items == null)
          const SizedBox.shrink()
        else if (items.isEmpty)
          const _EmptyRecent()
        else
          BrutalBox(
            radius: AppRadius.card,
            border: AppStroke.thick,
            shadow: AppShadow.l,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.xs),
            child: Column(children: [
              for (var i = 0; i < items.length; i++)
                TxRow(
                  key: ValueKey(items[i].id),
                  title: items[i].title,
                  amount: items[i].amount,
                  kind: items[i].kind,
                  color: items[i].color,
                  meta: items[i].meta,
                  badge: items[i].badge,
                  amountHidden: hidden,
                  divider: i < items.length - 1,
                  receipt: items[i].receiptId != null,
                  onTap: () => context.push(items[i].receiptId != null
                      ? AppRoutes.receipt(items[i].receiptId!)
                      : AppRoutes.edit(items[i].id)),
                ),
            ]),
          ),
      ],
    );
  }
}

class _EmptyRecent extends StatelessWidget {
  const _EmptyRecent();

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      radius: AppRadius.card,
      border: AppStroke.thick,
      shadow: AppShadow.l,
      padding: const EdgeInsets.all(AppSpace.big),
      child: Column(children: [
        const DompiMascot(mood: DompiMood.happy, size: AppSize.dompiSmall, excludeFromSemantics: true),
        const SizedBox(height: AppSpace.lg),
        const Text('Belum ada transaksi nih', style: AppText.cardTitle, textAlign: TextAlign.center),
        const SizedBox(height: AppSpace.xs),
        const Text(
          'Yuk catat jajan pertamamu, biar Dompi bisa bantu jagain duitmu!',
          style: AppText.hint,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.xxl),
        BrutalButton(
          label: 'Catat sekarang',
          size: BrutalButtonSize.small,
          expand: false,
          onPressed: () => context.push(AppRoutes.add),
        ),
      ]),
    );
  }
}
