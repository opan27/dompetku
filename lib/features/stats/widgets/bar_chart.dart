import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/stats_providers.dart';
import '../stats_controller.dart';

/// Kartu grafik batang 6 bulan (lama → baru). Tap batang → [onPick] bulan itu;
/// batang terpilih hijau + bayangan + label nilai ringkas di atasnya, tahan
/// lama → tooltip nominal lengkap.
class StatsBarChart extends StatelessWidget {
  const StatsBarChart({super.key, required this.bars, required this.selected, required this.onPick});

  final List<MonthTotal> bars;
  final DateTime selected;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final max = bars.fold(0, (m, b) => b.expense > m ? b.expense : m);
    return BrutalBox(
      key: const Key('stats-chart'),
      radius: AppRadius.cardLarge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Tap batang untuk lihat bulannya', style: AppText.statsHint),
          const SizedBox(height: AppSpace.md),
          SizedBox(
            height: AppSize.statsChart,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < bars.length; i++)
                  Expanded(
                    child: _BarSlot(
                      bar: bars[i],
                      max: max,
                      color: AppPalette.statsBars[i % AppPalette.statsBars.length],
                      selected: bars[i].month == selected,
                      onTap: () => onPick(bars[i].month),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu kolom batang. Seluruh kolom (termasuk celah antar batang) jadi area
/// sentuh supaya lebarnya tetap >= 44 di HP kecil.
class _BarSlot extends StatelessWidget {
  const _BarSlot({
    required this.bar,
    required this.max,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final MonthTotal bar;
  final int max;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = statsBarLabel(bar);
    final reserve = MediaQuery.textScalerOf(context).scale(AppSize.statsTipReserve);
    final animate = !MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        key: ValueKey('stats-bar-${bar.month.year}-${bar.month.month}'),
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final room = (box.maxHeight - reserve).clamp(AppSize.statsBarMin, double.infinity);
                  final raw = max <= 0 ? 0.0 : room * bar.expense / max;
                  final target = raw.clamp(AppSize.statsBarMin, room);
                  return TweenAnimationBuilder<double>(
                    tween: Tween(begin: animate ? 0 : target, end: target),
                    duration: animate ? AppDuration.pop : Duration.zero,
                    curve: Curves.easeOutBack,
                    builder: (_, h, __) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (selected)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: h + AppSpace.sm,
                            child: Center(child: _Tip(rupiahShort(bar.expense))),
                          ),
                        Positioned(
                          left: AppSize.statsBarGap / 2,
                          right: AppSize.statsBarGap / 2,
                          bottom: 0,
                          height: h.clamp(0, room),
                          child: _Bar(color: selected ? AppColors.green : color, selected: selected),
                        ),
                      ],
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                statsMonthShort(bar.month),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: selected ? AppText.chip : AppText.meta,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.color, required this.selected});

  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.statsBarTop),
            bottom: Radius.circular(AppRadius.statsBarBottom),
          ),
          border: Border.all(color: AppColors.ink, width: AppStroke.medium),
          boxShadow: AppShadow.hard(selected ? AppShadow.l : AppShadow.none),
        ),
      );
}

/// Label nilai ringkas (kuning) di atas batang terpilih.
class _Tip extends StatelessWidget {
  const _Tip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: BrutalBox(
          key: const Key('stats-bar-tip'),
          color: AppColors.yellow,
          radius: AppRadius.statsTip,
          border: AppStroke.thin,
          shadow: AppShadow.none,
          padding: AppSpace.statsTip,
          child: Text(text, style: AppText.badge, maxLines: 1),
        ),
      );
}
