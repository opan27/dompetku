import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../../core/theme.dart';

/// Satu potongan konfeti (posisi & gerak tetap, dihitung sekali).
@immutable
class ConfettiPiece {
  const ConfettiPiece({
    required this.left,
    required this.width,
    required this.height,
    required this.color,
    required this.round,
    required this.duration,
    required this.delay,
  });

  /// Posisi horizontal 0..1 dari lebar layar.
  final double left;
  final double width;
  final double height;
  final Color color;

  /// Bulat (radius penuh) atau kotak (sudut 2).
  final bool round;
  final Duration duration;
  final Duration delay;
}

const _colors = [
  AppColors.red,
  AppColors.green,
  AppColors.chartPurple,
  AppColors.orange,
  AppColors.surface,
  AppColors.chartBlue,
];
const _widths = [10.0, 12.0, 14.0];
const _heights = [10.0, 16.0, 20.0];
const _squareRadius = 2.0;

/// Potongan konfeti acak tapi tetap (seed) supaya tampilan konsisten.
List<ConfettiPiece> buildConfetti({int count = AppMotion.confettiCount, int seed = 7}) {
  final r = math.Random(seed);
  final span = AppDuration.confettiMax - AppDuration.confettiMin;
  return List.generate(count, (_) {
    return ConfettiPiece(
      left: r.nextDouble(),
      width: _widths[r.nextInt(_widths.length)],
      height: _heights[r.nextInt(_heights.length)],
      color: _colors[r.nextInt(_colors.length)],
      round: r.nextBool(),
      duration: AppDuration.confettiMin + span * r.nextDouble(),
      delay: AppDuration.confettiDelayMax * r.nextDouble(),
    );
  });
}

/// Konfeti jatuh berulang (DESIGN.md §2): potongan bergaris 2 px, jatuh
/// ≥ 900 px sambil berputar 540°. Hanya hiasan: tidak menangkap sentuhan dan
/// tidak dibaca pembaca layar. Pemanggil yang memutuskan tampil/tidak
/// (mis. disembunyikan saat "kurangi gerak").
class ConfettiRain extends StatefulWidget {
  const ConfettiRain({super.key});

  @override
  State<ConfettiRain> createState() => _ConfettiRainState();
}

class _ConfettiRainState extends State<ConfettiRain> with SingleTickerProviderStateMixin {
  final _pieces = buildConfetti();
  final _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) => _elapsed.value = e)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          key: const Key('confetti'),
          size: Size.infinite,
          painter: ConfettiPainter(_pieces, _elapsed),
        ),
      ),
    );
  }
}

class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.pieces, this.elapsed) : super(repaint: elapsed);

  final List<ConfettiPiece> pieces;
  final ValueListenable<Duration> elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    final t = elapsed.value.inMicroseconds;
    final fall = math.max(AppMotion.confettiFall, size.height + 2 * AppMotion.confettiStart);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppStroke.thin
      ..color = AppColors.ink;
    final fill = Paint();
    for (final p in pieces) {
      final local = t - p.delay.inMicroseconds;
      if (local < 0) continue;
      final phase = (local % p.duration.inMicroseconds) / p.duration.inMicroseconds;
      final rect = Rect.fromCenter(center: Offset.zero, width: p.width, height: p.height);
      final radius = p.round ? math.min(p.width, p.height) / 2 : _squareRadius;
      final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas
        ..save()
        ..translate(p.left * size.width, -AppMotion.confettiStart + fall * phase)
        ..rotate(AppMotion.confettiSpinDeg * math.pi / 180 * phase)
        ..drawRRect(shape, fill..color = p.color)
        ..drawRRect(shape, stroke)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) => old.pieces != pieces || old.elapsed != elapsed;
}
