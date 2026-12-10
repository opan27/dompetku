import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart' show AppRoutes;
import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'budget_controller.dart';
import 'widgets/budget_tab.dart';
import 'widgets/goal_form_sheet.dart';
import 'widgets/target_tab.dart';

/// Budget & Target (PRD §6.9, docs/design/09-budget-target.html): tab
/// Budget (limit per kategori bulan berjalan) dan Target (tabungan impian).
/// Logika di budget_controller.dart & goals_controller.dart.
///
/// `/budget?tab=target` membuka tab Target langsung (lihat
/// [budgetTabLocation]). Ganti tab memperbarui query itu, jadi tab terakhir
/// tetap terbuka saat kembali lewat nav bawah.
class BudgetScreen extends ConsumerStatefulWidget {
  const BudgetScreen({super.key, this.initialTab = BudgetTab.budget});

  final BudgetTab initialTab;

  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  late BudgetTab _tab = widget.initialTab;
  GoRouter? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (router == _router) return;
    _router?.routeInformationProvider.removeListener(_syncFromRoute);
    _router = router;
    router?.routeInformationProvider.addListener(_syncFromRoute);
    _syncFromRoute();
  }

  @override
  void dispose() {
    _router?.routeInformationProvider.removeListener(_syncFromRoute);
    super.dispose();
  }

  /// Ikuti `?tab=` di URL (mis. tombol cepat "Target" di Beranda).
  void _syncFromRoute() {
    final router = _router;
    if (router == null) return;
    final tab = budgetTabFromUri(router.routeInformationProvider.value.uri);
    if (tab != null && tab != _tab && mounted) setState(() => _tab = tab);
  }

  void _select(BudgetTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    final router = _router;
    if (router != null && router.routeInformationProvider.value.uri.path == AppRoutes.budget) {
      router.go(budgetTabLocation(tab));
    }
  }

  void _add() {
    if (_tab == BudgetTab.budget) {
      openNewLimit(context, ref);
    } else {
      openGoalForm(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final budget = _tab == BudgetTab.budget;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            BrutalScreenHeader(
              title: 'Budget & Target',
              showBack: false,
              trailing: BrutalIconButton(
                icon: const BrutalIcon(BrutalIcons.plus, strokeWidth: AppStroke.iconBold),
                label: budget ? 'Atur limit baru' : 'Tambah target',
                color: AppColors.yellow,
                onPressed: _add,
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
            BrutalTabs<BudgetTab>(
              items: const [
                BrutalTabItem(value: BudgetTab.budget, label: 'Budget'),
                BrutalTabItem(value: BudgetTab.target, label: 'Target'),
              ],
              value: _tab,
              onChanged: _select,
            ),
            const SizedBox(height: AppSpace.xxl),
            if (budget) const BudgetTabView() else const TargetTabView(),
          ],
        ),
      ),
    );
  }
}
