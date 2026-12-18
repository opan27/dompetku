import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart' show DebtDirection;
import '../../../data/providers.dart';
import '../debts_controller.dart';
import 'debt_wallet_choice.dart';

/// Bottom sheet "Catat cicilan": nominal (maks sisa), pintasan "Isi semua
/// sisanya", Simpan. Ditutup dengan pesan snackbar.
class PaymentSheet extends ConsumerStatefulWidget {
  const PaymentSheet({super.key, required this.debt});

  final DebtView debt;

  @override
  ConsumerState<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<PaymentSheet> {
  final _amount = TextEditingController();
  String? _error;
  bool _busy = false;

  /// Pilihan dompet user; null [_picked] = belum memilih (pakai bawaan).
  int? _walletId;
  bool _picked = false;

  /// Bawaan: dompet utangnya kalau masih aktif, selain itu tidak dari dompet.
  int? _effectiveWallet(List<WalletWithBalance> active) {
    if (_picked) return _walletId;
    final id = widget.debt.debt.walletId;
    return active.any((w) => w.id == id) ? id : null;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _clearError() => _error == null ? null : setState(() => _error = null);

  Future<void> _save(int remaining, int? walletId) async {
    final amount = amountOf(_amount);
    if (amount > remaining) {
      setState(() => _error = 'Kebanyakan, sisanya cuma ${rupiah(remaining)}.');
      return;
    }
    setState(() => _busy = true);
    final error = await ref.read(debtsControllerProvider).addPayment(widget.debt.debt.id, amount, walletId: walletId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      final done = amount == remaining ? ' Lunas!' : '';
      Navigator.of(context).pop('Cicilan ${rupiah(amount)} dicatat.$done');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Pakai data terbaru (sisa bisa berubah selama sheet terbuka).
    final v = ref.watch(debtViewProvider(widget.debt.debt.id)).valueOrNull ?? widget.debt;
    final remaining = v.remaining;
    final wallets = ref.watch(walletsProvider).valueOrNull;
    final walletId = _effectiveWallet(wallets ?? const []);
    return BrutalSheet(
      title: 'Catat cicilan ${v.debt.person}',
      children: [
        Text('Sisa ${rupiah(remaining)}', style: AppText.body),
        const SizedBox(height: AppSpace.section),
        AmountField(label: 'Nominal cicilan', controller: _amount, onChanged: _clearError),
        const SizedBox(height: AppSpace.md),
        Align(
          alignment: Alignment.centerLeft,
          child: BrutalLink(
            label: 'Isi semua sisanya',
            semanticLabel: 'Isi semua sisanya, ${rupiah(remaining)}',
            onTap: () {
              _amount.text = '$remaining';
              _clearError();
            },
          ),
        ),
        const SizedBox(height: AppSpace.section),
        DebtWalletChoice(
          key: const Key('payment-wallet'),
          label: v.debt.direction == DebtDirection.theyOweMe ? 'Masuk ke dompet' : 'Bayar dari dompet',
          selectedId: walletId,
          enabled: !_busy,
          onPick: (id) => setState(() {
            _picked = true;
            _walletId = id;
            _error = null;
          }),
        ),
        SheetError(_error),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(
            label: 'Simpan',
            // Tunggu daftar dompet termuat supaya dompet bawaan tidak terlewat.
            onPressed: _busy || remaining <= 0 || wallets == null ? null : () => _save(remaining, walletId)),
      ],
    );
  }
}
