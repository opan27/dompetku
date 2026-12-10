import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/stats_providers.dart';
import '../stats_controller.dart';

/// Chip bulan (tahun terpilih) yang bisa digeser horizontal. Menjorok selebar
/// layar (padding 24 di dalam list), gradasi pudar di tepi selama masih ada
/// lanjutan, dan bulan terpilih otomatis digeser ke tengah.
class MonthChips extends ConsumerStatefulWidget {
  const MonthChips({super.key, required this.range});

  final StatsRange range;

  @override
  ConsumerState<MonthChips> createState() => _MonthChipsState();
}

class _MonthChipsState extends ConsumerState<MonthChips> {
  final _keys = <DateTime, GlobalKey>{};
  final _scroll = ScrollController();

  /// Bulan + isi list yang terakhir dipastikan terlihat (hindari geser berulang).
  String? _revealed;
  bool _first = true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Geser HANYA list ini (bukan list vertikal induk) supaya chip bulan
  /// terpilih berada di tengah.
  void _reveal(DateTime month) {
    final box = _keys[month]?.currentContext?.findRenderObject();
    if (!mounted || box == null || !_scroll.hasClients) return;
    final p = _scroll.position;
    final target = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0.5).offset.clamp(0.0, p.maxScrollExtent);
    if (_first) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target, duration: AppDuration.select, curve: Curves.easeOut);
    }
    _first = false;
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(statsMonthProvider);
    final months = widget.range.monthsOf(selected.year);
    if (months.isEmpty) return const SizedBox.shrink();
    final revealKey = '$selected ${months.first} ${months.length}';
    if (_revealed != revealKey && months.contains(selected)) {
      _revealed = revealKey;
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(selected));
    }
    return SizedBox(
      height: AppSize.statsMonthRow,
      child: ScrollFade(
        // Maks 12 chip: semua dibangun sekaligus supaya bulan terpilih
        // selalu bisa diukur & digeser terlihat.
        child: SingleChildScrollView(
          key: const Key('stats-months'),
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenH),
          child: Row(
            children: [
              for (final m in months) ...[
                if (m != months.first) const SizedBox(width: AppSpace.md),
                Center(
                  key: _keys.putIfAbsent(m, GlobalKey.new),
                  child: BrutalChip(
                    label: statsMonthShort(m),
                    selected: m == selected,
                    onTap: () => ref.read(statsSelectionProvider.notifier).select(m),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
