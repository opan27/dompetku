import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';

/// Baris CategoryTile horizontal, isinya hanya kategori sesuai [type].
/// Menjorok penuh selebar layar (padding kiri-kanan ada di dalam list).
class CategoryRow extends ConsumerWidget {
  const CategoryRow({super.key, required this.type, required this.selectedId, required this.onPick});

  final TxType type;
  final int? selectedId;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesByTypeProvider(type)).valueOrNull ?? const <Category>[];
    const height = AppSize.categoryTileHeight + AppSize.categoryRowPadTop + AppSize.categoryRowPadBottom;
    if (cats.isEmpty) {
      return const SizedBox(
        height: height,
        child: Center(child: Text('Belum ada kategori buat tipe ini.', style: AppText.caption)),
      );
    }
    return SizedBox(
      height: height,
      child: ListView.separated(
        key: const Key('add-categories'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
            AppSpace.screenH, AppSize.categoryRowPadTop, AppSpace.screenH, AppSize.categoryRowPadBottom),
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpace.lg),
        itemBuilder: (_, i) {
          final c = cats[i];
          return CategoryTile(
            label: c.name,
            icon: BrutalIcon(categoryIconOf(c.icon), size: AppSize.categoryIcon),
            color: colorFromHex(c.color),
            selected: c.id == selectedId,
            onTap: () => onPick(c.id),
          );
        },
      ),
    );
  }
}
