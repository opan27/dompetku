import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_box.dart' show innerRadius;

/// Status warna progress (sesuai status budget PRD §5).
enum BrutalProgressTone {
  safe(AppColors.greenLight, [AppColors.green, AppColors.greenLight]),
  warning(AppColors.orange, [AppColors.orange, AppColors.orangeLight]),
  danger(AppColors.red, [AppColors.red, AppColors.peach]);

  const BrutalProgressTone(this.color, this.stripes);
  final Color color;
  final List<Color> stripes;
}

/// Bar progress bergaris tebal. Isi diakhiri garis kanan 2.5,
/// lebar beranimasi 400 ms saat nilai berubah. Opsi motif strip diagonal 45°.
class BrutalProgress extends StatelessWidget {
  const BrutalProgress({
    super.key,
    required this.value,
    this.tone = BrutalProgressTone.safe,
    this.color,
    this.striped = false,
    this.height = AppSize.progress,
    this.background = AppColors.bg,
    this.semanticLabel,
  });

  /// Rasio 0..1 (di atas 1 dipotong jadi penuh). Bukan nominal uang.
  final double value;
  final BrutalProgressTone tone;

  /// Menimpa warna isi dari [tone] (mis. warna kategori di statistik).
  final Color? color;
  final bool striped;
  final double height;
  final Color background;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final fill = color ?? tone.color;
    return Semantics(
      label: semanticLabel,
      value: '${(v * 100).round()}%',
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(color: AppColors.ink, width: AppStroke.medium),
        ),
        // Clip di dalam garis supaya isian tidak menimpa lengkung garis.
        child: ClipRRect(
          borderRadius: innerRadius(BorderRadius.circular(height / 2), AppStroke.medium),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: v),
            duration: AppDuration.progress,
            curve: Curves.easeOutCubic,
            builder: (_, t, __) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: t,
              heightFactor: 1,
              child: t <= 0
                  ? const SizedBox.shrink()
                  : Container(
                      decoration: BoxDecoration(
                        color: striped ? null : fill,
                        border: t >= 1
                            ? null
                            : const Border(right: BorderSide(color: AppColors.ink, width: AppStroke.medium)),
                      ),
                      child: striped ? CustomPaint(painter: _StripePainter(tone.stripes)) : null,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Strip diagonal −45° bergantian dua warna, lebar [AppSize.stripeWidth].
class _StripePainter extends CustomPainter {
  _StripePainter(this.colors);
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    const w = AppSize.stripeWidth;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors[0]);
    final paint = Paint()..color = colors[1];
    final h = size.height;
    // Pita jajaran genjang miring, mulai sebelum kiri agar menutup seluruh tinggi.
    for (var x = -h; x < size.width + h; x += 2 * w) {
      final path = Path()
        ..moveTo(x + w, 0)
        ..lineTo(x + 2 * w, 0)
        ..lineTo(x + 2 * w - h, h)
        ..lineTo(x + w - h, h)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => old.colors != colors;
}
