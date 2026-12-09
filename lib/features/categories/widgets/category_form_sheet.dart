import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../categories_controller.dart';
import 'category_icon_picker.dart';

/// Form tambah / ubah kategori di bottom sheet: nama, jenis, ikon, warna.
/// Mode ubah punya tombol hapus. Ditutup dengan pesan untuk snackbar.
class CategoryFormSheet extends ConsumerStatefulWidget {
  const CategoryFormSheet({super.key, this.category, this.initialType = TxType.expense});

  /// null = kategori baru.
  final Category? category;

  /// Jenis awal kategori baru (ikut tab yang sedang dibuka).
  final TxType initialType;

  @override
  ConsumerState<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<CategoryFormSheet> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late TxType _type = widget.category?.type ?? widget.initialType;
  late String _icon = widget.category?.icon ?? categoryIconChoices.first.$1;
  late String _color = widget.category?.color ?? colorToHex(AppPalette.pastel.first);
  String? _error;
  bool _busy = false;

  CategoriesController get _c => ref.read(categoriesControllerProvider);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final draft = CategoryDraft(id: widget.category?.id, name: _name.text, type: _type, icon: _icon, color: _color);
    setState(() => _busy = true);
    final error = await _c.save(draft);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      Navigator.of(context).pop(widget.category == null
          ? 'Kategori ${draft.name.trim()} siap dipakai!'
          : 'Kategori disimpan.');
    }
  }

  Future<void> _delete(Category cat) async {
    setState(() => _busy = true);
    final inUse = await _c.isInUse(cat.id);
    if (!mounted) return;
    if (inUse) {
      setState(() {
        _busy = false;
        _error = 'Kategori ini masih dipakai transaksi, jadi belum bisa dihapus. Ganti namanya aja ya.';
      });
      return;
    }
    final ok = await showBrutalConfirm(
      context,
      title: 'Hapus ${cat.name}?',
      message: 'Budget kategori ini ikut terhapus dan nggak bisa dibalikin.',
      confirmLabel: 'Ya, hapus',
      danger: true,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      return;
    }
    final error = await _c.delete(cat.id);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop('Kategori ${cat.name} dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.category;
    return BrutalSheet(
      title: existing == null ? 'Tambah kategori' : 'Ubah kategori',
      children: [
        BrutalTextField(
          label: 'Nama kategori',
          hint: 'Misal: Jajan, Bensin, Bonus',
          controller: _name,
          maxLength: categoryNameMaxLength,
          textInputAction: TextInputAction.done,
          onChanged: (_) => _error == null ? null : setState(() => _error = null),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.md),
          Semantics(liveRegion: true, child: Text(_error!, style: AppText.label.copyWith(color: AppColors.redText))),
        ],
        const SizedBox(height: AppSpace.section),
        const Text('Jenis', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final t in const [TxType.expense, TxType.income])
            BrutalChip(
              label: categoryTypeLabel(t),
              selected: t == _type,
              onTap: () => setState(() {
                _type = t;
                _error = null;
              }),
            ),
        ]),
        const SizedBox(height: AppSpace.section),
        const Text('Ikon', style: AppText.label),
        const SizedBox(height: AppSpace.md),
        CategoryIconPicker(
          selected: _icon,
          color: colorFromHex(_color),
          onChanged: (v) => setState(() => _icon = v),
        ),
        const SizedBox(height: AppSpace.section),
        const Text('Warna', style: AppText.label),
        const SizedBox(height: AppSpace.md),
        BrutalColorPicker(
          selected: colorFromHex(_color),
          onChanged: (c) => setState(() => _color = colorToHex(c)),
        ),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: 'Simpan', onPressed: _busy ? null : _save),
        if (existing != null) ...[
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: 'Hapus kategori',
            variant: BrutalButtonVariant.danger,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : () => _delete(existing),
          ),
        ],
      ],
    );
  }
}
