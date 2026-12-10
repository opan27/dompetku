import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_router.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../services/ocr/receipt_scanner.dart' show receiptScannerProvider;
import '../../budget/budget_controller.dart' show BudgetTab, budgetTabLocation;

/// Grid 4 tombol cepat: Catat (mint), Scan struk (sky, P1), Transfer (lilac), Target (peach).
/// Scan struk membuka Catat lalu langsung scan; di platform tanpa scanner
/// (web/desktop) cukup snackbar supaya grid tetap 4 sesuai desain.
class QuickActions extends ConsumerWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canScan = ref.watch(receiptScannerProvider).isSupported;
    void scan() => canScan
        ? context.push(AppRoutes.addScan)
        : showBrutalSnack(context, 'Scan struk cuma ada di aplikasi HP ya.');
    final actions = [
      _QuickAction('Catat', BrutalIcons.plus, AppColors.mint, () => context.push(AppRoutes.add)),
      _QuickAction('Scan struk', BrutalIcons.scan, AppColors.sky, scan),
      _QuickAction('Transfer', BrutalIcons.transfer, AppColors.lilac, () => context.push('${AppRoutes.add}?type=transfer')),
      _QuickAction('Target', BrutalIcons.target, AppColors.peach, () => context.go(budgetTabLocation(BudgetTab.target))),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.md),
          Expanded(child: actions[i]),
        ],
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(this.label, this.icon, this.color, this.onTap);

  final String label;
  final BrutalIcons icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Layar sempit: kotak mengecil (tetap ≥ 44) supaya bayangan muat.
      final size = math.max(AppSize.minTouch, math.min(AppSize.quickAction, c.maxWidth - AppShadow.m));
      return Column(
        children: [
          BrutalPressable(
            onPressed: onTap,
            color: color,
            width: size,
            height: size,
            radius: AppRadius.quickAction,
            border: AppStroke.medium,
            shadow: AppShadow.m,
            semanticLabel: label,
            child: BrutalIcon(icon, size: AppSize.quickActionIcon, strokeWidth: AppStroke.iconMedium),
          ),
          const SizedBox(height: AppSpace.sm),
          ExcludeSemantics(
            child: GestureDetector(
              onTap: onTap,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: AppText.tileLabel, maxLines: 1),
              ),
            ),
          ),
        ],
      );
    });
  }
}
