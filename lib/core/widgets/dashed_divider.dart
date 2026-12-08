import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// Garis putus-putus horizontal (pemisah antar baris, mis. antar [TxRow]).
class DashedDivider extends StatelessWidget {
  const DashedDivider({
    super.key,
    this.color = AppColors.divider,
    this.thickness = AppStroke.dashed,
  });

  final Color color;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: thickness,
        width: double.infinity,
        child: CustomPaint(painter: _DashPainter(color, thickness)),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.thickness);
  final Color color;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += AppSize.dash + AppSize.dashGap) {
      final w = (size.width - x).clamp(0.0, AppSize.dash);
      canvas.drawRect(Rect.fromLTWH(x, 0, w, thickness), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color || old.thickness != thickness;
}
