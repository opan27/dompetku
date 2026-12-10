import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/budget_providers.dart';
import '../goals_controller.dart';
import 'deposit_sheet.dart';
import 'dompi_talk_row.dart';
import 'goal_card.dart';
import 'goal_form_sheet.dart';
import 'tab_status.dart';

/// Isi tab Target (PRD §6.9): Dompi (rayakan target 100%) + balon, kartu
/// per target, tombol tambah target.
class TargetTabView extends ConsumerWidget {
  const TargetTabView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(goalsOverviewProvider).when(
          loading: () => const TabLoading(),
          error: (_, __) => const TabError('Target-nya gagal dimuat. Coba buka lagi ya.'),
          data: (o) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DompiTalkRow(talk: goalsTalk(o)),
              for (var i = 0; i < o.goals.length; i++) ...[
                const SizedBox(height: AppSpace.xxl),
                GoalCard(
                  key: ValueKey('goal-${o.goals[i].id}'),
                  goal: o.goals[i],
                  today: o.today,
                  color: goalCardColor(i),
                  onDeposit: () => openDepositSheet(context, o.goals[i]),
                  onEdit: () => openGoalForm(context, goal: o.goals[i]),
                ),
              ],
              const SizedBox(height: AppSpace.section),
              BrutalDashedButton(
                label: o.isEmpty ? 'Bikin target pertama' : 'Tambah target',
                onPressed: () => openGoalForm(context),
              ),
            ],
          ),
        );
  }
}
