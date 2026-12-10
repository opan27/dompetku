import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/budget_providers.dart';
import '../goals_controller.dart';
import 'amount_field.dart';
import 'deposit_history.dart';

/// Buka form tambah ([goal] null) / ubah target; tampilkan snackbar hasilnya.
Future<void> openGoalForm(BuildContext context, {GoalProgress? goal}) async {
  final message = await showBrutalSheet<String>(context, (_) => GoalFormSheet(goal: goal), useRootNavigator: true);
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Bottom sheet target: nama, nominal target, tenggat (opsional), Simpan;
/// mode ubah juga punya "Riwayat setoran" (hapus per setoran) dan "Hapus
/// target" (keduanya dengan konfirmasi).
class GoalFormSheet extends ConsumerStatefulWidget {
  const GoalFormSheet({super.key, this.goal});

  /// null = target baru.
  final GoalProgress? goal;

  @override
  ConsumerState<GoalFormSheet> createState() => _GoalFormSheetState();
}

class _GoalFormSheetState extends ConsumerState<GoalFormSheet> {
  late final _name = TextEditingController(text: widget.goal?.name ?? '');
  late final _target = TextEditingController(text: widget.goal == null ? '' : '${widget.goal!.target}');
  late DateTime? _deadline = widget.goal?.deadline?.toLocal();
  String? _error;
  bool _busy = false;

  GoalsController get _controller => ref.read(goalsControllerProvider);

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  void _clearError() => _error == null ? null : setState(() => _error = null);

  Future<void> _pickDeadline() async {
    final today = ref.read(todayProvider);
    final first = _deadline != null && _deadline!.isBefore(today) ? _deadline! : today;
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('id'),
      initialDate: _deadline ?? today.add(const Duration(days: AppSize.goalDefaultDeadlineDays)),
      firstDate: first,
      lastDate: DateTime(today.year + AppSize.goalDeadlineYears, 12, 31),
      helpText: 'Pilih tenggat',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null && mounted) setState(() => _deadline = picked);
  }

  Future<void> _save() async {
    final draft = GoalDraft(id: widget.goal?.id, name: _name.text, target: amountOf(_target), deadline: _deadline);
    setState(() => _busy = true);
    final error = await _controller.save(draft);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      final name = draft.name.trim();
      Navigator.of(context)
          .pop(widget.goal == null ? 'Target $name dibuat. Semangat nabung!' : 'Target $name disimpan.');
    }
  }

  Future<void> _delete() async {
    final goal = widget.goal!;
    final ok = await showBrutalConfirm(
      context,
      title: 'Hapus ${goal.name}?',
      message: 'Riwayat setorannya ikut kehapus. Uang yang udah dipindah ke Celengan tetap di sana kok.',
      confirmLabel: 'Ya, hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    await _controller.delete(goal.id);
    if (mounted) Navigator.of(context).pop('Target ${goal.name} dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final deadline = _deadline;
    return BrutalSheet(
      title: widget.goal == null ? 'Target baru' : 'Ubah target',
      children: [
        BrutalTextField(
          label: 'Nama target',
          hint: 'Misal: HP baru, Liburan Bali',
          controller: _name,
          maxLength: AppSize.goalNameMaxLength,
          textInputAction: TextInputAction.next,
          onChanged: (_) => _clearError(),
        ),
        const SizedBox(height: AppSpace.section),
        AmountField(label: 'Mau ngumpulin', controller: _target, onChanged: _clearError),
        const SizedBox(height: AppSpace.section),
        const Text('Tenggat (boleh kosong)', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(
            child: BrutalButton(
              label: deadline == null ? 'Pilih tanggal' : goalDateLabel(deadline),
              semanticLabel:
                  deadline == null ? 'Pilih tenggat' : 'Tenggat ${goalDateLabel(deadline)}, ketuk buat ganti',
              variant: BrutalButtonVariant.white,
              size: BrutalButtonSize.small,
              onPressed: _busy ? null : _pickDeadline,
            ),
          ),
          if (deadline != null) ...[
            const SizedBox(width: AppSpace.md),
            BrutalIconButton(
              icon: const BrutalIcon(BrutalIcons.close),
              label: 'Hapus tenggat',
              onPressed: _busy ? null : () => setState(() => _deadline = null),
            ),
          ],
        ]),
        SheetError(_error),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: 'Simpan', onPressed: _busy ? null : _save),
        if (widget.goal != null) ...[
          const SizedBox(height: AppSpace.huge),
          DepositHistory(goal: widget.goal!),
          const SizedBox(height: AppSpace.huge),
          BrutalButton(
            label: 'Hapus target',
            variant: BrutalButtonVariant.danger,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : _delete,
          ),
        ],
      ],
    );
  }
}
