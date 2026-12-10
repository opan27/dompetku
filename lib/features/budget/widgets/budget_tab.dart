import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/budget_providers.dart';
import '../../../data/database.dart' show CategoryTotal;
import '../budget_controller.dart';
import 'budget_row.dart';
import 'dompi_talk_row.dart';
import 'limit_sheet.dart';
import 'tab_status.dart';

/// Tombol + di header saat tab Budget: atur limit kategori yang belum punya.
Future<void> openNewLimit(BuildContext context, WidgetRef ref) async {
  final o = ref.read(currentBudgetOverviewProvider).valueOrNull;
  if (o == null) return;
  if (o.unbudgeted.isEmpty) {
    showBrutalSnack(context, 'Semua kategori pengeluaran udah punya limit.');
    return;
  }
  await openLimitSheet(context, month: o.month, choices: [for (final c in o.unbudgeted) c.category]);
}

/// Isi tab Budget (PRD §6.9): Dompi + balon, salin dari bulan lalu, kartu
/// bulan berisi budget per kategori, dan kategori yang belum punya limit.
class BudgetTabView extends ConsumerWidget {
  const BudgetTabView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(currentBudgetOverviewProvider).when(
          loading: () => const TabLoading(),
          error: (_, __) => const TabError('Budget-nya gagal dimuat. Coba buka lagi ya.'),
          data: (o) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DompiTalkRow(talk: budgetTalk(o)),
              if (o.canCopyFromPrevious) ...[
                const SizedBox(height: AppSpace.xxl),
                _CopyButton(
                  overview: o,
                  // Context tab (bukan tombol): tombol hilang begitu salinan masuk.
                  onDone: (message) {
                    if (context.mounted) showBrutalSnack(context, message);
                  },
                ),
              ],
              if (!o.isEmpty) ...[
                const SizedBox(height: AppSpace.xxl),
                _MonthCard(overview: o),
              ],
              if (o.unbudgeted.isNotEmpty) ...[
                const SizedBox(height: AppSpace.section),
                _Unbudgeted(overview: o),
              ],
              if (o.isEmpty && o.unbudgeted.isEmpty) ...[
                const SizedBox(height: AppSpace.section),
                const Text('Belum ada kategori pengeluaran. Bikin dulu di Kelola kategori ya.', style: AppText.caption),
              ],
            ],
          ),
        );
  }
}

/// "Salin dari bulan lalu (n)": nonaktif selama proses supaya ketuk dua kali
/// cepat tetap hanya sekali salin & satu snackbar.
class _CopyButton extends ConsumerStatefulWidget {
  const _CopyButton({required this.overview, required this.onDone});

  final BudgetOverview overview;
  final ValueChanged<String> onDone;

  @override
  ConsumerState<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends ConsumerState<_CopyButton> {
  bool _busy = false;

  Future<void> _copy() async {
    if (_busy) return;
    setState(() => _busy = true);
    final done = widget.onDone;
    final message = await ref.read(budgetControllerProvider).copyFromPrevious(widget.overview.month);
    done(message);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => BrutalButton(
        label: 'Salin dari bulan lalu (${widget.overview.copyableFromPrevious})',
        variant: BrutalButtonVariant.yellow,
        size: BrutalButtonSize.small,
        onPressed: _busy ? null : _copy,
      );
}

/// Kartu putih "Desember · sisa 23 hari" berisi [BudgetRow].
class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.overview});

  final BudgetOverview overview;

  @override
  Widget build(BuildContext context) {
    final o = overview;
    return BrutalBox(
      radius: AppRadius.cardLarge,
      shadow: AppShadow.lPlus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Semantics(header: true, child: Text(budgetMonthLabel(o), style: AppText.cardTitle))),
            Text(budgetDaysLabel(o), style: AppText.tileLabel),
          ]),
          for (final u in o.items) ...[
            const SizedBox(height: AppSpace.xxl),
            BudgetRow(
              key: ValueKey('budget-${u.category.id}'),
              usage: u,
              overview: o,
              onTap: () => openLimitSheet(context, month: o.month, category: u.category, limit: u.limit),
            ),
          ],
        ],
      ),
    );
  }
}

/// Kategori pengeluaran tanpa limit + tombol "Atur".
class _Unbudgeted extends StatelessWidget {
  const _Unbudgeted({required this.overview});

  final BudgetOverview overview;

  @override
  Widget build(BuildContext context) {
    final o = overview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: const Text('Belum ada limit', style: AppText.cardTitle)),
        const SizedBox(height: AppSpace.md),
        BrutalBox(
          radius: AppRadius.card,
          shadow: AppShadow.l,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < o.unbudgeted.length; i++) ...[
                if (i > 0) const DashedDivider(),
                _UnbudgetedRow(total: o.unbudgeted[i], month: o.month),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _UnbudgetedRow extends StatelessWidget {
  const _UnbudgetedRow({required this.total, required this.month});

  final CategoryTotal total;
  final String month;

  @override
  Widget build(BuildContext context) {
    final c = total.category;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: AppSpace.line),
            Text('${rupiah(total.total)} bulan ini', style: AppText.caption),
          ]),
        ),
        const SizedBox(width: AppSpace.md),
        BrutalButton(
          label: 'Atur',
          semanticLabel: 'Atur limit ${c.name}',
          variant: BrutalButtonVariant.white,
          size: BrutalButtonSize.small,
          expand: false,
          onPressed: () => openLimitSheet(context, month: month, category: c),
        ),
      ]),
    );
  }
}
