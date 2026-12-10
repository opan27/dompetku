import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../home_controller.dart';

/// Baris paylater di kartu saldo (PRD §6.3): "Utang paylater", "Uang bebas"
/// (= saldo − utang paylater), dan "Sisa limit" kalau ada limit. Hanya tampil
/// kalau ada utang paylater; ikut disamarkan tombol mata.
class PaylaterLines extends ConsumerWidget {
  const PaylaterLines({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(balanceSummaryProvider).valueOrNull;
    if (s == null || s.paylaterDebt <= 0) return const SizedBox.shrink();
    final hidden = ref.watch(homeHiddenProvider);
    final limit = s.remainingLimit;
    return Column(
      key: const Key('home-paylater'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: AppSpace.xl),
        const DashedDivider(color: AppColors.ink),
        const SizedBox(height: AppSpace.md),
        _Line(label: 'Utang paylater', value: s.paylaterDebt, hidden: hidden),
        _Line(label: 'Uang bebas', value: s.freeMoney, hidden: hidden, strong: true),
        if (limit != null) _Line(label: 'Sisa limit', value: limit, hidden: hidden),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, required this.hidden, this.strong = false});

  final String label;
  final int value;
  final bool hidden;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong ? AppText.labelHeavy : AppText.label;
    return Semantics(
      container: true,
      label: '$label ${hidden ? 'disembunyikan' : rupiah(value)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        child: Row(
          children: [
            Expanded(child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: AppSpace.md),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(hidden ? hiddenRupiah : rupiah(value), style: style, maxLines: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
