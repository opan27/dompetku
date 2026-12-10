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

  /// Saat potongan ini selesai jatuh [AppMotion.confettiCycles] kali.
  Duration get end => delay + duration * AppMotion.confettiCycles;
}

/// Saat semua potongan selesai jatuh; setelah ini konfeti berhenti.
Duration confettiEnd(List<ConfettiPiece> pieces) => pieces.fold(Duration.zero, (m, p) => p.end > m ? p.end : m);

const _colors = [
  AppColors.red,
  AppColors.green,
  AppColors.chartPurple,
  AppColors.orange,
  AppColors.surface,
  AppColors.chartBlue,
];

/// Potongan konfeti acak tapi tetap (seed) supaya tampilan konsisten.
List<ConfettiPiece> buildConfetti({int count = AppMotion.confettiCount, int seed = 7}) {
  final r = math.Random(seed);
  final span = AppDuration.confettiMax - AppDuration.confettiMin;
  return List.generate(count, (_) {
    return ConfettiPiece(
      left: r.nextDouble(),
      width: AppSize.confettiWidths[r.nextInt(AppSize.confettiWidths.length)],
      height: AppSize.confettiHeights[r.nextInt(AppSize.confettiHeights.length)],
      color: _colors[r.nextInt(_colors.length)],
      round: r.nextBool(),
      duration: AppDuration.confettiMin + span * r.nextDouble(),
      delay: AppDuration.confettiDelayMax * r.nextDouble(),
    );
  });
}

/// Konfeti jatuh (DESIGN.md §2): potongan bergaris 2 px, jatuh ≥ 900 px
/// sambil berputar 540°, [AppMotion.confettiCycles] kali per potongan lalu
/// berhenti (ticker mati, tidak repaint terus). Hanya hiasan: tidak menangkap sentuhan dan
/// tidak dibaca pembaca layar. Pemanggil yang memutuskan tampil/tidak
/// (mis. disembunyikan saat "kurangi gerak").
class ConfettiRain extends StatefulWidget {
  const ConfettiRain({super.key});

  @override
  State<ConfettiRain> createState() => _ConfettiRainState();
}

class _ConfettiRainState extends State<ConfettiRain> with SingleTickerProviderStateMixin {
  final _pieces = buildConfetti();
  late final _end = confettiEnd(_pieces);
  final _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration e) {
    _elapsed.value = e;
    if (e >= _end) _ticker.stop();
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
      // Belum mulai, atau sudah selesai jatuh (di bawah layar).
      if (local < 0 || local >= p.duration.inMicroseconds * AppMotion.confettiCycles) continue;
      final phase = (local % p.duration.inMicroseconds) / p.duration.inMicroseconds;
      final rect = Rect.fromCenter(center: Offset.zero, width: p.width, height: p.height);
      final radius = p.round ? math.min(p.width, p.height) / 2 : AppRadius.confettiSquare;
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
