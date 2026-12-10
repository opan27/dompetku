import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart' show Category;
import '../budget_controller.dart';
import 'amount_field.dart';

/// Buka sheet atur limit; tampilkan snackbar hasilnya.
///
/// [category] diisi = ubah limit kategori itu ([limit] = limit sekarang,
/// null kalau belum ada). Kosong = pilih dulu dari [choices].
Future<void> openLimitSheet(
  BuildContext context, {
  required String month,
  Category? category,
  int? limit,
  List<Category> choices = const [],
}) async {
  final message = await showBrutalSheet<String>(
    context,
    (_) => LimitSheet(month: month, category: category, limit: limit, choices: choices),
    useRootNavigator: true,
  );
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Bottom sheet atur limit budget satu kategori di bulan [month]:
/// (pilih kategori), nominal, Simpan, dan Hapus limit kalau sudah ada.
class LimitSheet extends ConsumerStatefulWidget {
  const LimitSheet({super.key, required this.month, this.category, this.limit, this.choices = const []});

  final String month;
  final Category? category;
  final int? limit;
  final List<Category> choices;

  @override
  ConsumerState<LimitSheet> createState() => _LimitSheetState();
}

class _LimitSheetState extends ConsumerState<LimitSheet> {
  late final _amount = TextEditingController(text: widget.limit == null ? '' : '${widget.limit}');
  late int? _categoryId = widget.category?.id ?? (widget.choices.length == 1 ? widget.choices.first.id : null);
  String? _error;
  bool _busy = false;

  BudgetController get _controller => ref.read(budgetControllerProvider);

  String get _name {
    final c = widget.category ?? widget.choices.where((c) => c.id == _categoryId).firstOrNull;
    return c?.name ?? 'kategori';
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = amountOf(_amount);
    setState(() => _busy = true);
    final error = await _controller.setLimit(categoryId: _categoryId, month: widget.month, amount: amount);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) Navigator.of(context).pop('Limit $_name jadi ${rupiah(amount)} sebulan.');
  }

  Future<void> _delete() async {
    final ok = await showBrutalConfirm(
      context,
      title: 'Hapus limit $_name?',
      message: 'Budget $_name bulan ini jadi tanpa limit. Transaksinya tetap aman kok.',
      confirmLabel: 'Ya, hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await _controller.deleteLimit(categoryId: widget.category!.id, month: widget.month);
    if (mounted) Navigator.of(context).pop('Limit $_name dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    return BrutalSheet(
      title: category == null ? 'Atur limit baru' : 'Limit ${category.name}',
      children: [
        if (category == null) ...[
          const Text('Kategori', style: AppText.label),
          const SizedBox(height: AppSpace.md),
          Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
            for (final c in widget.choices)
              BrutalChip(
                label: c.name,
                selected: c.id == _categoryId,
                onTap: () => setState(() {
                  _categoryId = c.id;
                  _error = null;
                }),
              ),
          ]),
          const SizedBox(height: AppSpace.section),
        ],
        AmountField(
          label: 'Limit sebulan',
          controller: _amount,
          onChanged: () => setState(() => _error = null),
        ),
        SheetError(_error),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: 'Simpan', onPressed: _busy ? null : _save),
        if (category != null && widget.limit != null) ...[
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: 'Hapus limit',
            variant: BrutalButtonVariant.danger,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : _delete,
          ),
        ],
      ],
    );
  }
}
