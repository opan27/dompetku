import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../bills_controller.dart';
import 'day_picker.dart';

/// Panjang nama tagihan maksimal (sama dengan validasi repository).
const billNameMaxLength = 40;

/// Bottom sheet tambah/ubah tagihan rutin: nama, nominal, kategori
/// pengeluaran (opsional), dompet, tanggal 1–31, Simpan. Mode ubah punya
/// "Hapus tagihan" dengan konfirmasi. Pop dengan pesan snackbar.
class BillFormSheet extends ConsumerStatefulWidget {
  const BillFormSheet({super.key, this.bill});

  /// null = tagihan baru.
  final RecurringBillView? bill;

  @override
  ConsumerState<BillFormSheet> createState() => _BillFormSheetState();
}

class _BillFormSheetState extends ConsumerState<BillFormSheet> {
  RecurringBill? get _old => widget.bill?.bill;
  late final _name = TextEditingController(text: _old?.name ?? '');
  late final _amount = TextEditingController(text: _old == null ? '' : '${_old!.amount}');
  late int? _categoryId = _old?.categoryId;
  late int? _walletId = _old?.walletId;
  late int _day = _old?.dayOfMonth ?? ref.read(todayProvider).day;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _clearError() => _error == null ? null : setState(() => _error = null);

  Future<void> _pickDay() async {
    final d = await showBillDayPicker(context, _day);
    if (d != null && mounted) setState(() => _day = d);
  }

  Future<void> _save(int? walletId) async {
    final draft = BillDraft(
      id: _old?.id,
      name: _name.text,
      amount: amountOf(_amount),
      walletId: walletId,
      dayOfMonth: _day,
      categoryId: _categoryId,
    );
    setState(() => _busy = true);
    final error = await ref.read(billsControllerProvider).save(draft);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      final name = draft.name.trim();
      Navigator.of(context).pop(_old == null ? 'Tagihan $name ditambah.' : 'Tagihan $name disimpan.');
    }
  }

  Future<void> _delete() async {
    final b = _old!;
    final ok = await showBrutalConfirm(
      context,
      title: 'Hapus tagihan ${b.name}?',
      message: 'Pengingatnya ikut hilang. Transaksi yang udah dicatat tetap aman kok.',
      confirmLabel: 'Ya, hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await ref.read(billsControllerProvider).delete(b.id);
    if (mounted) Navigator.of(context).pop('Tagihan ${b.name} dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final old = _old;
    final cats = ref.watch(categoriesByTypeProvider(TxType.expense)).valueOrNull ?? const <Category>[];
    final wallets =
        ref.watch(walletChoicesProvider((from: old?.walletId, to: null))).valueOrNull ?? const <WalletWithBalance>[];
    // Dompet bawaan tagihan baru: dompet pertama.
    final walletId = _walletId ?? (wallets.isEmpty ? null : wallets.first.id);
    return BrutalSheet(
      title: old == null ? 'Tambah tagihan' : 'Ubah tagihan',
      children: [
        BrutalTextField(
          label: 'Nama tagihan',
          hint: 'Misal: Kos, Listrik, Spotify',
          controller: _name,
          maxLength: billNameMaxLength,
          textInputAction: TextInputAction.next,
          onChanged: (_) => _clearError(),
        ),
        const SizedBox(height: AppSpace.section),
        AmountField(label: 'Nominal', controller: _amount, onChanged: _clearError),
        const SizedBox(height: AppSpace.section),
        const Text('Kategori (boleh kosong)', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final c in cats)
            BrutalChip(
              label: c.name,
              selected: _categoryId == c.id,
              onTap: () => setState(() => _categoryId = _categoryId == c.id ? null : c.id),
            ),
        ]),
        const SizedBox(height: AppSpace.section),
        const Text('Dibayar dari dompet', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final w in wallets)
            BrutalChip(label: w.name, selected: walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
        ]),
        const SizedBox(height: AppSpace.section),
        const Text('Jatuh tempo tiap bulan', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        BrutalButton(
          label: 'Tanggal $_day',
          semanticLabel: 'Jatuh tempo tanggal $_day, ketuk buat ganti',
          variant: BrutalButtonVariant.white,
          size: BrutalButtonSize.small,
          onPressed: _busy ? null : _pickDay,
        ),
        SheetError(_error),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: 'Simpan', onPressed: _busy ? null : () => _save(walletId)),
        if (old != null) ...[
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: 'Hapus tagihan',
            variant: BrutalButtonVariant.danger,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : _delete,
          ),
        ],
      ],
    );
  }
}
