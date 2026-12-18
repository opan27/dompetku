import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart' show ReceiptDetail;
import '../receipt_review_controller.dart' show receiptHasTime;
import 'review_top.dart' show receiptMeta;

/// Kartu kertas struk (font mono, sedikit miring, bawah bergerigi): toko,
/// waktu, item tercentang, subtotal, diskon, pajak, TOTAL.
class ReceiptPaper extends StatelessWidget {
  const ReceiptPaper({super.key, required this.detail});

  final ReceiptDetail detail;

  @override
  Widget build(BuildContext context) {
    final r = detail.receipt;
    final at = r.purchasedAt.toLocal();
    final merchant = r.merchant.trim();
    return Transform.rotate(
      angle: AppSize.receiptTiltDeg * math.pi / 180,
      child: CustomPaint(
        painter: const _PaperPainter(),
        child: Padding(
          padding: AppSpace.receiptPaper.copyWith(bottom: AppSpace.receiptPaper.bottom + AppSize.receiptTeeth),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(merchant.isEmpty ? 'Struk belanja' : merchant, style: AppText.titleSmall, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.xxs),
            Text(
              receiptMeta(at, hasTime: receiptHasTime(at), method: r.paymentMethod, methodPrefix: 'dibayar '),
              style: AppText.receiptMonoMuted,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.lg),
            const DashedDivider(color: AppColors.paperDash),
            const SizedBox(height: AppSpace.sm),
            for (final i in detail.includedItems)
              Padding(
                padding: AppSpace.receiptPaperRow,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: i.name),
                      TextSpan(text: '\n${i.qty} × ${ribuan(i.unitPrice)}', style: AppText.receiptMonoMuted),
                    ]), style: AppText.receiptMono),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Text(ribuan(i.lineTotal), style: AppText.receiptMonoAmount),
                ]),
              ),
            const SizedBox(height: AppSpace.md),
            const DashedDivider(color: AppColors.paperDash),
            const SizedBox(height: AppSpace.sm),
            _line('Subtotal', ribuan(r.subtotal)),
            if (r.discount > 0) _line('Diskon', ribuan(-r.discount)),
            if (r.taxIncluded) _line('PPN (termasuk)', ribuan(0)),
            if (r.tax > 0 && !r.taxIncluded) _line('Pajak', ribuan(r.tax)),
            if (r.adjustment != 0) _line('Penyesuaian', ribuan(r.adjustment, sign: true)),
            _line('TOTAL', ribuan(r.total), style: AppText.receiptMonoTotal),
          ]),
        ),
      ),
    );
  }

  Widget _line(String label, String value, {TextStyle style = AppText.receiptMono}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs / 2),
        child: Row(children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ]),
      );
}

/// Kertas + garis tebal + bayangan keras, sisi bawah bergerigi.
class _PaperPainter extends CustomPainter {
  const _PaperPainter();

  Path _shape(Size size) {
    const half = AppStroke.medium / 2;
    final w = size.width, bottom = size.height - AppSize.receiptTeeth;
    final teeth = math.max(1, (w / AppSize.receiptToothWidth).round());
    final step = (w - 2 * half) / teeth;
    final path = Path()
      ..moveTo(half, bottom)
      ..lineTo(half, half)
      ..lineTo(w - half, half)
      ..lineTo(w - half, bottom);
    // Gerigi dari kanan ke kiri: turun-naik tiap setengah langkah.
    for (var t = teeth - 1; t >= 0; t--) {
      final x = half + t * step;
      path
        ..lineTo(x + step / 2, size.height - half)
        ..lineTo(x, bottom);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shape(size);
    canvas.drawPath(shape.shift(const Offset(AppShadow.lPlus, AppShadow.lPlus)), Paint()..color = AppColors.ink);
    canvas.drawPath(shape, Paint()..color = AppColors.paper);
    canvas.drawPath(
      shape,
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppStroke.medium
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PaperPainter oldDelegate) => false;
}
