import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import 'widgets/bill_card.dart';
import 'widgets/bill_form_sheet.dart';
import 'widgets/due_summary.dart';
import 'widgets/reminder_toggle_row.dart';

/// Tagihan rutin (PRD §6.11 & §7, T-31): sakelar "Pengingat tagihan",
/// ringkasan jatuh tempo terdekat (tagihan, utang, paylater), daftar tagihan
/// bulanan (sakelar aktif, ketuk = ubah), tombol "Tambah tagihan".
/// Logika di bills_controller.dart.
class BillsScreen extends ConsumerWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(recurringBillsProvider).valueOrNull;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            const BrutalScreenHeader(title: 'Tagihan rutin'),
            const SizedBox(height: AppSpace.xxl),
            const BrutalMenuGroup(children: [ReminderToggleRow()]),
            const SizedBox(height: AppSpace.section),
            const DueSummaryCard(),
            const SizedBox(height: AppSpace.huge),
            Semantics(header: true, child: const Text('Tagihan bulanan', style: AppText.section)),
            const SizedBox(height: AppSpace.xl),
            if (bills != null && bills.isEmpty)
              const Text('Belum ada tagihan. Yuk catat kos, listrik, atau langganan biar nggak kelewat!',
                  style: AppText.hint),
            for (final b in bills ?? const <RecurringBillView>[]) ...[
              BillCard(key: ValueKey('bill-${b.id}'), bill: b, onTap: () => openBillForm(context, bill: b)),
              const SizedBox(height: AppSpace.xxl),
            ],
            const SizedBox(height: AppSpace.md),
            BrutalDashedButton(label: 'Tambah tagihan', onPressed: () => openBillForm(context)),
          ],
        ),
      ),
    );
  }
}

/// Buka sheet tambah ([bill] null) / ubah tagihan, lalu snackbar hasilnya.
Future<void> openBillForm(BuildContext context, {RecurringBillView? bill}) async {
  final message = await showBrutalSheet<String>(context, (_) => BillFormSheet(bill: bill));
  if (message != null && context.mounted) showBrutalSnack(context, message);
}
