import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../categories_controller.dart';

/// Daftar kategori satu jenis yang bisa diurutkan (tahan & geser pegangan ⠿).
/// Urutan disimpan langsung; tampilan memakai salinan lokal supaya baris tidak
/// "loncat balik" selagi menunggu stream DB.
class CategoryList extends ConsumerStatefulWidget {
  const CategoryList({super.key, required this.type, required this.onEdit, this.header, this.footer});

  final TxType type;
  final void Function(Category category) onEdit;
  final Widget? header;
  final Widget? footer;

  @override
  ConsumerState<CategoryList> createState() => _CategoryListState();
}

class _CategoryListState extends ConsumerState<CategoryList> {
  /// Urutan lokal sementara (null = ikut stream DB).
  List<Category>? _local;

  Future<void> _onReorder(List<Category> items, int oldIndex, int newIndex) async {
    final ids = reorderedIds([for (final c in items) c.id], oldIndex, newIndex);
    final byId = {for (final c in items) c.id: c};
    setState(() => _local = [for (final id in ids) byId[id]!]);
    final messenger = ScaffoldMessenger.of(context);
    final error = await ref.read(categoriesControllerProvider).reorder(ids);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error), behavior: SnackBarBehavior.floating));
    }
    if (mounted) setState(() => _local = null);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(categoriesByTypeProvider(widget.type));
    final items = _local ?? async.valueOrNull;
    if (items == null) {
      return async.hasError
          ? const Center(child: Text('Waduh, kategori gagal dimuat. Coba buka lagi ya.', style: AppText.bodyMed))
          : const SizedBox.shrink();
    }
    return ReorderableListView.builder(
      key: ValueKey('category-list-${widget.type.name}'),
      padding: const EdgeInsets.fromLTRB(AppSpace.screenH, 0, AppSpace.screenH, AppSpace.huge),
      buildDefaultDragHandles: false,
      header: widget.header,
      footer: widget.footer,
      itemCount: items.length,
      onReorder: (o, n) => _onReorder(items, o, n),
      itemBuilder: (context, i) => Padding(
        key: ValueKey(items[i].id),
        padding: const EdgeInsets.only(bottom: AppSpace.lg),
        child: _CategoryRow(category: items[i], index: i, onTap: () => widget.onEdit(items[i])),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.index, required this.onTap});

  final Category category;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      radius: AppRadius.tile,
      border: AppStroke.medium,
      shadow: AppShadow.s,
      padding: EdgeInsets.zero,
      child: Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Ubah kategori ${category.name}',
            excludeSemantics: true,
            onTap: onTap,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl, vertical: AppSpace.lg),
                child: Row(children: [
                  BrutalBox(
                    width: AppSize.txIcon,
                    height: AppSize.txIcon,
                    color: colorFromHex(category.color),
                    radius: AppRadius.txIcon,
                    border: AppStroke.thin,
                    shadow: AppShadow.none,
                    padding: EdgeInsets.zero,
                    alignment: Alignment.center,
                    child: BrutalIcon(categoryIconOf(category.icon)),
                  ),
                  const SizedBox(width: AppSpace.xl),
                  Expanded(
                    child: Text(category.name, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ]),
              ),
            ),
          ),
        ),
        ReorderableDragStartListener(
          index: index,
          child: Tooltip(
            message: 'Tahan & geser untuk ubah urutan ${category.name}',
            child: const SizedBox(
              width: AppSize.minTouch,
              height: AppSize.minTouch,
              child: Center(child: BrutalIcon(BrutalIcons.grip, strokeWidth: AppStroke.grip)),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.xs),
      ]),
    );
  }
}
