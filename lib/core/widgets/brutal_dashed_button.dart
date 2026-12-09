import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'brutal_icon.dart';

/// Tombol garis putus-putus 3 px tanpa latar (mis. "Tambah dompet", "Catat utang baru"):
/// tinggi 56, radius 18, ikon + 20 dan teks 15/900.
class BrutalDashedButton extends StatelessWidget {
  const BrutalDashedButton({super.key, required this.label, required this.onPressed, this.icon = BrutalIcons.plus});

  final String label;
  final VoidCallback? onPressed;
  final BrutalIcons icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onPressed,
        child: CustomPaint(
          painter: const _DashedRRectPainter(),
          child: SizedBox(
            height: AppSize.dashedButton,
            width: double.infinity,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BrutalIcon(icon, size: AppSize.icon, strokeWidth: AppStroke.iconBold),
                const SizedBox(width: AppSpace.md),
                Flexible(
                  child: Text(label,
                      style: AppText.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const half = AppStroke.thick / 2;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(half, half, size.width - AppStroke.thick, size.height - AppStroke.thick),
      const Radius.circular(AppRadius.dashedButton - half),
    );
    final paint = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppStroke.thick;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + AppSize.dashLong), paint);
        d += AppSize.dashLong + AppSize.dashLongGap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter oldDelegate) => false;
}
