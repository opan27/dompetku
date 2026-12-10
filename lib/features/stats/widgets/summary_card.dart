import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/stats_providers.dart';
import '../stats_controller.dart';

/// Kartu mint: total keluar periode terpilih (judul = bulan kunci), label
/// periode, dan chip naik/turun vs periode lalu.
class StatsSummaryCard extends StatelessWidget {
  const StatsSummaryCard({super.key, required this.month, this.data, this.firstMonth = false, this.periodLabel});

  final DateTime month;

  /// `null` = masih memuat.
  final StatsData? data;
  final bool firstMonth;

  /// Mis. "Periode 28 Nov – 30 Des"; null = belum ada data.
  final String? periodLabel;

  @override
  Widget build(BuildContext context) {
    final d = data;
    final delta = d == null ? null : statsDelta(d, firstMonth: firstMonth);
    return BrutalBox(
      key: const Key('stats-summary'),
      color: AppColors.mint,
      radius: AppRadius.cardLarge,
      padding: AppSpace.statsSummary,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Keluar ${statsMonthName(month)}', style: AppText.label),
                const SizedBox(height: AppSpace.xxs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    d == null ? '…' : rupiah(d.expense),
                    key: const Key('stats-total'),
                    style: AppText.statsAmount,
                    maxLines: 1,
                  ),
                ),
                if (periodLabel != null)
                  Text(periodLabel!, key: const Key('stats-period'), style: AppText.tileLabel),
              ],
            ),
          ),
          if (delta != null) ...[
            const SizedBox(width: AppSpace.md),
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: Semantics(
                label: '${delta.trend > 0 ? 'Naik ' : delta.trend < 0 ? 'Turun ' : ''}${delta.label}',
                excludeSemantics: true,
                child: BrutalChip(
                  key: const Key('stats-delta'),
                  label: delta.label,
                  color: delta.trend > 0 ? AppColors.peach : AppColors.surface,
                  icon: delta.trend == 0 ? null : _Trend(up: delta.trend > 0),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Segitiga padat ▲/▼ (digambar sendiri: glyph ▲ tidak ada di Lexend).
class _Trend extends StatelessWidget {
  const _Trend({required this.up});

  final bool up;

  @override
  Widget build(BuildContext context) => CustomPaint(
        key: Key(up ? 'stats-trend-up' : 'stats-trend-down'),
        size: const Size.square(AppSize.statsTrend),
        painter: _TrianglePainter(up: up),
      );
}

class _TrianglePainter extends CustomPainter {
  _TrianglePainter({required this.up});

  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = up
        ? (Path()
          ..moveTo(w / 2, 0)
          ..lineTo(w, h)
          ..lineTo(0, h))
        : (Path()
          ..moveTo(0, 0)
          ..lineTo(w, 0)
          ..lineTo(w / 2, h));
    canvas.drawPath(path..close(), Paint()..color = AppColors.ink);
  }

  @override
  bool shouldRepaint(_TrianglePainter old) => old.up != up;
}
