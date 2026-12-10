import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../account_controller.dart';

/// Buka sheet pengaturan periode budget. Berhasil simpan → snackbar.
Future<void> openBudgetPeriodSheet(BuildContext context, BudgetPeriodSettings current) async {
  final message = await showBrutalSheet<String>(
    context,
    (_) => BudgetPeriodSheet(initial: current),
    useRootNavigator: true,
  );
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Pilih 1 dari 3 mode periode budget (+ tanggal mulai untuk tanggal tetap),
/// pratinjau periode berjalan langsung berubah, lalu Simpan.
class BudgetPeriodSheet extends ConsumerStatefulWidget {
  const BudgetPeriodSheet({super.key, required this.initial});

  final BudgetPeriodSettings initial;

  @override
  ConsumerState<BudgetPeriodSheet> createState() => _BudgetPeriodSheetState();
}

class _BudgetPeriodSheetState extends ConsumerState<BudgetPeriodSheet> {
  late BudgetPeriodSettings _draft = widget.initial;
  bool _busy = false;
  String? _error;

  void _pick(BudgetPeriodMode m) => setState(() {
        _draft = _draft.copyWith(mode: m);
        _error = null;
      });

  Future<void> _pickDay() async {
    final d = await showBrutalDayPicker(
      context,
      current: _draft.day,
      max: BudgetPeriodSettings.maxDay,
      title: 'Tanggal mulai periode',
      hint: 'Pilih 1–28 biar tiap bulan pasti kebagian.',
    );
    if (d != null && mounted) setState(() => _draft = _draft.copyWith(day: d));
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final error = await ref.read(accountControllerProvider).saveBudgetPeriod(_draft);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(budgetPeriodSavedMessage);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final preview = ref.watch(budgetPeriodPreviewProvider(_draft)).valueOrNull;
    return BrutalSheet(
      title: 'Periode budget',
      children: [
        const Text('Budget, sisa per hari, dan statistik dihitung per periode ini.', style: AppText.hint),
        const SizedBox(height: AppSpace.section),
        for (final m in budgetPeriodModeOrder) ...[
          _ModeOption(mode: m, selected: _draft.mode == m, onTap: () => _pick(m)),
          const SizedBox(height: AppSpace.lg),
        ],
        if (_draft.mode == BudgetPeriodMode.fixedDay) ...[
          BrutalPressable(
            key: const Key('period-day'),
            onPressed: _pickDay,
            radius: AppRadius.tile,
            padding: AppSpace.field,
            height: AppSize.minTouch,
            semanticLabel: '${budgetPeriodDayLabel(_draft.day)}, ganti tanggal',
            child: Row(children: [
              Expanded(child: Text(budgetPeriodDayLabel(_draft.day), style: AppText.body)),
              const BrutalIcon(BrutalIcons.chevronDown, size: AppSize.menuGlyph, strokeWidth: AppStroke.iconBold),
            ]),
          ),
          const SizedBox(height: AppSpace.lg),
        ],
        const SizedBox(height: AppSpace.xs),
        Semantics(
          liveRegion: true,
          child: BrutalBox(
            key: const Key('period-preview'),
            color: AppColors.mint,
            radius: AppRadius.tile,
            border: AppStroke.medium,
            shadow: AppShadow.none,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Periode berjalan jadi', style: AppText.tileLabel),
              const SizedBox(height: AppSpace.xxs),
              Text(preview?.labelFor(today, markEstimate: true) ?? '…', style: AppText.body),
            ]),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.lg),
          Text(_error!, style: AppText.hint.copyWith(color: AppColors.redText)),
        ],
        const SizedBox(height: AppSpace.big),
        BrutalButton(label: 'Simpan', onPressed: _busy ? null : _save),
      ],
    );
  }
}

/// Kartu pilihan mode: judul + penjelasan singkat, terpilih = kuning.
class _ModeOption extends StatelessWidget {
  const _ModeOption({required this.mode, required this.selected, required this.onTap});

  final BudgetPeriodMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = budgetPeriodModeTitle(mode);
    final isDefault = mode == BudgetPeriodSettings.defaults.mode;
    return BrutalPressable(
      key: ValueKey('period-${mode.name}'),
      onPressed: onTap,
      width: double.infinity,
      radius: AppRadius.tile,
      color: selected ? AppColors.yellow : AppColors.surface,
      shadow: selected ? AppShadow.none : AppShadow.m,
      padding: const EdgeInsets.all(AppSpace.xl),
      alignment: Alignment.centerLeft,
      selected: selected,
      semanticLabel: '$title${isDefault ? ' (bawaan)' : ''}. ${budgetPeriodModeHint(mode)}',
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Radio(on: selected),
        const SizedBox(width: AppSpace.lg),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(title, style: AppText.body),
              if (isDefault) const BrutalChip(label: 'BAWAAN', color: AppColors.mint),
            ]),
            const SizedBox(height: AppSpace.xxs),
            Text(budgetPeriodModeHint(mode), style: AppText.meta),
          ]),
        ),
      ]),
    );
  }
}

/// Bulatan pilihan: terisi hitam kalau dipilih.
class _Radio extends StatelessWidget {
  const _Radio({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => BrutalBox(
        width: AppSize.radioDot,
        height: AppSize.radioDot,
        radius: AppRadius.pill,
        border: AppStroke.thin,
        shadow: AppShadow.none,
        padding: const EdgeInsets.all(AppSpace.xs),
        child: on
            ? const DecoratedBox(decoration: BoxDecoration(color: AppColors.ink, shape: BoxShape.circle))
            : const SizedBox.shrink(),
      );
}
