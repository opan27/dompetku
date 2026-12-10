import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'widgets/balance_card.dart';
import 'widgets/budget_alert_card.dart';
import 'widgets/home_header.dart';
import 'widgets/notif_draft_card.dart';
import 'widgets/quick_actions.dart';
import 'widgets/recent_transactions.dart';

/// Beranda (PRD §6.3, docs/design/02-beranda.html). Semua data realtime dari
/// stream DB lewat provider di home_controller.dart / data-layer, jadi saldo
/// langsung berubah setelah transaksi disimpan.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: const [
            HomeHeader(),
            SizedBox(height: AppSpace.section),
            BalanceCard(),
            // Kartu konfirmasi catat otomatis (punya jarak atas sendiri).
            HomeDraftsSection(),
            // Dompi mengintip 14 px ke celah ini (desain: tetap 16).
            SizedBox(height: AppSpace.section),
            QuickActions(),
            SizedBox(height: AppSpace.section),
            BudgetAlertCard(),
            RecentTransactions(),
          ],
        ),
      ),
    );
  }
}
