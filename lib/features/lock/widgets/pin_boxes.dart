import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// 6 kotak PIN: kosong putih; terisi kuning + bayangan M + titik hitam pop;
/// [done] = mint (PIN tersimpan). Goyang + getar setiap [shakeTick] naik.
class PinBoxes extends StatelessWidget {
  const PinBoxes({
    super.key,
    required this.filled,
    required this.length,
    this.done = false,
    this.shakeTick = 0,
  });

  final int filled;
  final int length;
  final bool done;
  final int shakeTick;

  @override
  Widget build(BuildContext context) {
    final count = done ? length : filled;
    return Semantics(
      label: '$count dari $length angka terisi',
      liveRegion: true,
      child: ExcludeSemantics(
        child: PinShake(
          trigger: shakeTick,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.md),
                _PinBox(filled: i < count, done: done),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PinBox extends StatelessWidget {
  const _PinBox({required this.filled, required this.done});

  final bool filled;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return BrutalBox(
      width: AppSize.pinBoxWidth,
      height: AppSize.pinBoxHeight,
      color: filled ? (done ? AppColors.mint : AppColors.yellow) : AppColors.surface,
      radius: AppRadius.pinBox,
      border: AppStroke.medium,
      shadow: filled ? AppShadow.m : AppShadow.none,
      padding: EdgeInsets.zero,
      alignment: Alignment.center,
      child: AnimatedScale(
        scale: filled ? 1 : 0,
        duration: still ? Duration.zero : AppDuration.pinPop,
        curve: Curves.easeOutBack,
        child: const DecoratedBox(
          decoration: BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
          child: SizedBox.square(dimension: AppSize.pinDot),
        ),
      ),
    );
  }
}

/// Goyang kiri-kanan (redam) + getar ringan setiap [trigger] berubah.
/// Tanpa goyang kalau sistem minta kurangi gerak.
class PinShake extends StatefulWidget {
  const PinShake({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  State<PinShake> createState() => _PinShakeState();
}

class _PinShakeState extends State<PinShake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AppDuration.shake);

  @override
  void didUpdateWidget(PinShake old) {
    super.didUpdateWidget(old);
    if (old.trigger == widget.trigger) return;
    HapticFeedback.heavyImpact();
    if (!MediaQuery.disableAnimationsOf(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value;
          final dx = math.sin(t * AppMotion.shakeCycles * 2 * math.pi) * AppMotion.shakeOffset * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
      );
}
