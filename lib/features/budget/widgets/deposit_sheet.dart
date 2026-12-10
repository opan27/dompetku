import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/budget_providers.dart';
import '../goals_controller.dart';
import 'amount_field.dart';

/// Buka sheet "+ Tabung" untuk [goal]; tampilkan snackbar hasilnya.
Future<void> openDepositSheet(BuildContext context, GoalProgress goal) async {
  final message = await showBrutalSheet<String>(context, (_) => DepositSheet(goal: goal), useRootNavigator: true);
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Bottom sheet "+ Tabung": nominal, opsi "Potong saldo dompet" (pilih
/// dompet asal → uangnya pindah ke dompet Celengan), Simpan.
class DepositSheet extends ConsumerStatefulWidget {
  const DepositSheet({super.key, required this.goal});

  final GoalProgress goal;

  @override
  ConsumerState<DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends ConsumerState<DepositSheet> {
  final _amount = TextEditingController();
  bool _cut = false;
  int? _walletId;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _clearError() => _error == null ? null : setState(() => _error = null);

  /// Peringatan saldo minus untuk nominal sekarang; null kalau aman.
  String? _overdraft(WalletWithBalance? from) => from == null
      ? null
      : depositOverdraftWarning(amount: amountOf(_amount), walletName: from.name, balance: from.balance);

  Future<void> _save(List<WalletWithBalance> wallets) async {
    final amount = amountOf(_amount);
    final from = _cut ? _selected(wallets) : null;
    final warning = _overdraft(from);
    if (warning != null) {
      setState(() => _busy = true);
      final ok = await showBrutalConfirm(
        context,
        title: 'Saldo ${from!.name} bakal minus',
        message: '$warning Tetap mau tabung ${rupiah(amount)}?',
        confirmLabel: 'Tetap tabung',
      );
      if (!mounted) return;
      if (!ok) return setState(() => _busy = false);
    }
    setState(() => _busy = true);
    final error = await ref
        .read(goalsControllerProvider)
        .deposit(goalId: widget.goal.id, amount: amount, cut: _cut, fromWalletId: from?.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      final via = from == null ? '' : ' dari ${from.name} ke Celengan';
      Navigator.of(context).pop('${rupiah(amount)} ditabung$via buat ${widget.goal.name}!');
    }
  }

  /// Dompet asal terpilih; default dompet pertama.
  WalletWithBalance? _selected(List<WalletWithBalance> wallets) {
    for (final w in wallets) {
      if (w.id == _walletId) return w;
    }
    return wallets.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final wallets = ref.watch(depositSourceWalletsProvider).valueOrNull ?? const <WalletWithBalance>[];
    final selected = _selected(wallets);
    return BrutalSheet(
      title: 'Tabung buat ${widget.goal.name}',
      children: [
        AmountField(label: 'Nominal', controller: _amount, onChanged: _clearError),
        const SizedBox(height: AppSpace.section),
        Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Potong saldo dompet', style: AppText.body),
              SizedBox(height: AppSpace.line),
              Text('Uangnya dipindah ke dompet Celengan', style: AppText.caption),
            ]),
          ),
          const SizedBox(width: AppSpace.md),
          BrutalToggle(
            value: _cut,
            semanticLabel: 'Potong saldo dompet',
            onChanged: _busy
                ? null
                : (v) => setState(() {
                      _cut = v;
                      _error = null;
                    }),
          ),
        ]),
        if (_cut) ...[
          const SizedBox(height: AppSpace.xl),
          const Text('Dari dompet', style: AppText.label),
          const SizedBox(height: AppSpace.md),
          if (wallets.isEmpty)
            const Text('Belum ada dompet lain. Bikin dulu di menu Dompet ya.', style: AppText.caption)
          else ...[
            // Wrap (bukan list geser): semua dompet langsung kelihatan.
            Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
              for (final w in wallets)
                BrutalChip(
                  label: w.name,
                  selected: w.id == selected?.id,
                  onTap: () => setState(() => _walletId = w.id),
                ),
            ]),
            const SizedBox(height: AppSpace.sm),
            Text('Saldo ${selected!.name}: ${rupiah(selected.balance)}', style: AppText.caption),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _amount,
              builder: (_, __, ___) => SheetError(_overdraft(selected), key: const Key('deposit-overdraft')),
            ),
          ],
        ],
        SheetError(_error),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: 'Tabung', onPressed: _busy ? null : () => _save(wallets)),
      ],
    );
  }
}
