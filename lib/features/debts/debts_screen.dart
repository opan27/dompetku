import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import 'debts_controller.dart';
import 'widgets/debt_flows.dart';
import 'widgets/debt_list.dart';
import 'widgets/debt_summary.dart';
import 'widgets/paid_section.dart';

/// Utang & piutang (PRD §6.10, docs/design/11-utang.html): ringkasan dua
/// kartu, tab Piutang/Utang, kartu per orang (ingatkan via WA / catat
/// cicilan / lunas), tombol "Catat utang baru", dan bagian "Sudah lunas".
/// Logika di debts_controller.dart.
class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(debtsTabProvider);
    final lists = ref.watch(debtListsProvider).valueOrNull;
    final theyOwe = lists?.open(DebtDirection.theyOweMe).length;
    final iOwe = lists?.open(DebtDirection.iOwe).length;
    String count(int? n) => n == null ? '' : ' ($n)';

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            const BrutalScreenHeader(title: 'Utang & piutang'),
            const SizedBox(height: AppSpace.xxl),
            const DebtSummaryCards(),
            const SizedBox(height: AppSpace.xxl),
            BrutalTabs<DebtDirection>(
              items: [
                BrutalTabItem(value: DebtDirection.theyOweMe, label: 'Piutang${count(theyOwe)}'),
                BrutalTabItem(value: DebtDirection.iOwe, label: 'Utang${count(iOwe)}'),
              ],
              value: tab,
              onChanged: (v) => ref.read(debtsTabProvider.notifier).state = v,
            ),
            const SizedBox(height: AppSpace.xxl),
            if (lists != null) DebtList(direction: tab, debts: lists.open(tab)),
            const SizedBox(height: AppSpace.huge),
            BrutalDashedButton(
              label: 'Catat utang baru',
              onPressed: () => openDebtForm(context, direction: tab),
            ),
            if (lists != null) PaidSection(debts: lists.paid(tab)),
          ],
        ),
      ),
    );
  }
}
