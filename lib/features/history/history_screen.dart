import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'widgets/history_filters.dart';
import 'widgets/history_list.dart';
import 'widgets/history_search_field.dart';

/// Riwayat (PRD §6.7, docs/design/10-riwayat.html): cari, chip filter,
/// grup per hari + total bersih, lazy load, tap = edit, geser = hapus.
/// [walletId] = filter awal dari kartu Dompet (`/history?wallet=3`).
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, this.walletId});

  final int? walletId;

  @override
  Widget build(BuildContext context) {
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
                  const BrutalScreenHeader(title: 'Riwayat'),
                  const SizedBox(height: AppSpace.xxl),
                  HistorySearchField(walletArg: walletId),
                  const SizedBox(height: AppSpace.xxl),
                  HistoryFilters(walletArg: walletId),
                ],
              ),
            ),
            Expanded(child: HistoryList(walletArg: walletId)),
          ],
        ),
      ),
    );
  }
}
