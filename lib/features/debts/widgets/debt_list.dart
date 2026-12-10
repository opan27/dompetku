import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import 'debt_card.dart';
import 'debt_flows.dart';

/// Kartu-kartu utang yang belum lunas untuk satu arah (gap 14), atau ajakan
/// Dompi kalau kosong.
class DebtList extends ConsumerWidget {
  const DebtList({super.key, required this.direction, required this.debts});

  final DebtDirection direction;
  final List<DebtView> debts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (debts.isEmpty) return _Empty(direction: direction);
    final today = ref.watch(todayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, v) in debts.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.xxl),
          DebtCard(
            key: ValueKey('debt-${v.debt.id}'),
            debt: v,
            today: today,
            onDetail: () => openDebtForm(context, debt: v),
            onPrimary: () => direction == DebtDirection.theyOweMe
                ? remindDebt(context, ref, v)
                : openPaymentSheet(context, v),
            onPaid: () => markDebtPaid(context, ref, v),
          ),
        ],
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.direction});

  final DebtDirection direction;

  @override
  Widget build(BuildContext context) {
    final text = direction == DebtDirection.theyOweMe
        ? 'Belum ada yang utang ke kamu. Kalau ada yang pinjem, catat di sini ya!'
        : 'Kamu lagi nggak punya utang. Mantap!';
    return Row(
      children: [
        const DompiMascot(size: AppSize.dompiSmall, excludeFromSemantics: true),
        const SizedBox(width: AppSpace.xl),
        Expanded(child: SpeechBubble(text: text)),
      ],
    );
  }
}
