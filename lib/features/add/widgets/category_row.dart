import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';

/// Jarak antar tile kategori.
const _gap = AppSpace.lg;

/// Lebar tile supaya di layar selebar [rowWidth] terlihat 4 tile penuh +
/// ±1/3 tile ke-5 mengintip (tanda list bisa digeser).
double categoryTileWidthFor(double rowWidth) {
  const visible = AppSize.categoryVisibleTiles;
  final w = (rowWidth - AppSpace.screenH - visible * _gap) / (visible + AppSize.categoryPeekFraction);
  return w.clamp(AppSize.categoryTileMinWidth, AppSize.categoryTileMaxWidth);
}

/// Baris CategoryTile horizontal, isinya hanya kategori sesuai [type].
/// Menjorok penuh selebar layar (padding kiri-kanan 24 ada di dalam list),
/// gradasi pudar di kanan selama list masih berlanjut, dan kategori terpilih
/// otomatis digeser supaya terlihat penuh.
class CategoryRow extends ConsumerStatefulWidget {
  const CategoryRow({super.key, required this.type, required this.selectedId, required this.onPick});

  final TxType type;
  final int? selectedId;
  final ValueChanged<int> onPick;

  @override
  ConsumerState<CategoryRow> createState() => _CategoryRowState();
}

class _CategoryRowState extends ConsumerState<CategoryRow> {
  final _scroll = ScrollController();
  bool _more = false;

  /// Kategori terpilih yang sudah dipastikan terlihat (hindari geser berulang).
  int? _revealed;
  bool _firstReveal = true;

  @override
  void didUpdateWidget(CategoryRow old) {
    super.didUpdateWidget(old);
    if (old.type != widget.type && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetrics m) {
    final more = m.hasContentDimensions && m.pixels < m.maxScrollExtent - 1;
    if (more != _more) setState(() => _more = more);
    return false;
  }

  /// Geser list supaya tile ke-[index] (beserta bayangannya) terlihat penuh.
  void _reveal(int index, double tileWidth) {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position;
    final left = AppSpace.screenH + index * (tileWidth + _gap);
    final right = left + tileWidth;
    var target = p.pixels;
    if (left - AppSpace.screenH < p.pixels) {
      target = left - AppSpace.screenH;
    } else if (right + AppSpace.screenH > p.pixels + p.viewportDimension) {
      target = right + AppSpace.screenH - p.viewportDimension;
    }
    target = target.clamp(0.0, p.maxScrollExtent);
    if (target == p.pixels) return;
    if (_firstReveal) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target, duration: AppDuration.select, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(categoriesByTypeProvider(widget.type)).valueOrNull ?? const <Category>[];
    const tileH = AppSize.categoryTileCompactHeight;
    const height = tileH + AppSize.categoryRowPadTop + AppSize.categoryRowPadBottom;
    if (cats.isEmpty) {
      return const SizedBox(
        height: height,
        child: Center(child: Text('Belum ada kategori buat tipe ini.', style: AppText.caption)),
      );
    }
    return SizedBox(
      height: height,
      child: LayoutBuilder(builder: (context, box) {
        final tileW = categoryTileWidthFor(box.maxWidth);
        final index = cats.indexWhere((c) => c.id == widget.selectedId);
        if (index >= 0 && _revealed != widget.selectedId) {
          _revealed = widget.selectedId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _reveal(index, tileW);
            _firstReveal = false;
          });
        } else if (index < 0) {
          _revealed = null;
          _firstReveal = false;
        }
        return Stack(
          children: [
            NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) => _onMetrics(n.metrics),
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) => _onMetrics(n.metrics),
                child: ListView.separated(
                  key: const Key('add-categories'),
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  // Kiri-kanan 24: tile pertama sejajar konten, tile terakhir
                  // dan bayangannya tidak mepet tepi.
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.screenH, AppSize.categoryRowPadTop, AppSpace.screenH, AppSize.categoryRowPadBottom),
                  itemCount: cats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: _gap),
                  itemBuilder: (_, i) {
                    final c = cats[i];
                    return CategoryTile(
                      label: c.name,
                      icon: BrutalIcon(categoryIconOf(c.icon), size: AppSize.categoryIcon),
                      color: colorFromHex(c.color),
                      width: tileW,
                      height: tileH,
                      selected: c.id == widget.selectedId,
                      onTap: () => widget.onPick(c.id),
                    );
                  },
                ),
              ),
            ),
            // Gradasi pudar = masih ada lanjutan; hilang di ujung list.
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: AppSize.scrollFade,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  key: const Key('add-categories-fade'),
                  opacity: _more ? 1 : 0,
                  duration: AppDuration.select,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [AppColors.bg.withValues(alpha: 0), AppColors.bg]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}
