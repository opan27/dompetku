import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../home_drafts_controller.dart';

/// Sheet "Ubah" draft catat otomatis: jenis masuk/keluar, nominal, kategori,
/// dompet → simpan jadi transaksi `auto`. Pop `true` kalau tersimpan.
class DraftEditSheet extends ConsumerStatefulWidget {
  const DraftEditSheet({super.key, required this.view, this.initialWalletId});

  final NotifDraftView view;

  /// Dompet yang sudah dipilih di kartu (menimpa dompet draft).
  final int? initialWalletId;

  @override
  ConsumerState<DraftEditSheet> createState() => _DraftEditSheetState();
}

class _DraftEditSheetState extends ConsumerState<DraftEditSheet> {
  static const _types = [
    BrutalTabItem(value: TxType.expense, label: 'Keluar', activeColor: AppColors.peach),
    BrutalTabItem(value: TxType.income, label: 'Masuk', activeColor: AppColors.mint),
  ];

  late TxType _type = widget.view.draft.type;
  late final _amount = TextEditingController(text: '${widget.view.draft.amount}');
  late int? _categoryId = widget.view.category?.id;
  late int? _walletId = widget.initialWalletId ?? widget.view.wallet?.id;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _setType(TxType t) => setState(() {
        if (t == _type) return;
        _type = t;
        // Kategori beda per jenis.
        _categoryId = null;
        _error = null;
      });

  bool get _canSave => !_busy && amountOf(_amount) > 0 && _categoryId != null && _walletId != null;

  Future<void> _save() async {
    setState(() => _busy = true);
    final error = await ref.read(homeDraftActionsProvider).confirm(
          widget.view.id,
          type: _type,
          amount: amountOf(_amount),
          categoryId: _categoryId,
          walletId: _walletId,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesByTypeProvider(_type)).valueOrNull ?? const <Category>[];
    final wallets = ref.watch(walletsProvider).valueOrNull ?? const <WalletWithBalance>[];
    final cp = widget.view.draft.counterparty;
    return BrutalSheet(
      title: 'Ubah sebelum simpan',
      children: [
        if (cp != null) ...[
          Text(cp, style: AppText.labelHeavy, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: AppSpace.xl),
        ],
        BrutalTabs<TxType>(items: _types, value: _type, onChanged: _setType),
        const SizedBox(height: AppSpace.section),
        AmountField(label: 'Nominal', controller: _amount, onChanged: () => setState(() => _error = null)),
        const SizedBox(height: AppSpace.section),
        const Text('Kategori', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        DraftChoiceWrap(
          keyPrefix: 'draft-cat',
          items: [for (final c in categories) (id: c.id, label: c.name)],
          selected: _categoryId,
          empty: 'Belum ada kategori buat jenis ini.',
          onPick: (id) => setState(() => _categoryId = id),
        ),
        const SizedBox(height: AppSpace.section),
        const Text('Dompet', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        DraftChoiceWrap(
          keyPrefix: 'draft-wallet',
          items: [for (final w in wallets) (id: w.id, label: w.name)],
          selected: _walletId,
          empty: 'Belum ada dompet aktif.',
          onPick: (id) => setState(() => _walletId = id),
        ),
        SheetError(_error),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: _busy ? 'Menyimpan…' : 'Simpan', onPressed: _canSave ? _save : null),
      ],
    );
  }
}

/// Pilihan chip yang membungkus ke baris berikut (semua pilihan terlihat,
/// tanpa list geser). Dipakai juga untuk memilih dompet di kartu draft.
class DraftChoiceWrap extends StatelessWidget {
  const DraftChoiceWrap({
    super.key,
    required this.keyPrefix,
    required this.items,
    required this.selected,
    required this.empty,
    required this.onPick,
  });

  final String keyPrefix;
  final List<({int id, String label})> items;
  final int? selected;
  final String empty;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Text(empty, style: AppText.caption);
    return Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
      for (final i in items)
        BrutalChip(
          key: ValueKey('$keyPrefix-${i.id}'),
          label: i.label,
          selected: i.id == selected,
          onTap: () => onPick(i.id),
        ),
    ]);
  }
}
