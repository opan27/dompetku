import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../tokens.dart';

/// Ekspresi Dompi (PRD §4.5).
enum DompiMood {
  happy('Dompi lagi senang'),
  wave('Dompi melambai, halo!'),
  celebrate('Dompi lagi rayain'),
  panic('Dompi lagi panik');

  const DompiMood(this.defaultLabel);

  /// Label aksesibilitas bawaan.
  final String defaultLabel;

  /// Path aset SVG di `assets/dompi/`.
  String get asset => 'assets/dompi/dompi_$name.svg';
}

/// Maskot Dompi: SVG per mood + animasi bob (melayang, loop) dan pop
/// (skala 0.6 → 1.08 → 1 saat muncul / ganti mood).
///
/// Animasi mati kalau [animate] `false` atau sistem minta kurangi gerak
/// (`MediaQuery.disableAnimations`), jadi aman untuk widget test.
class DompiMascot extends StatefulWidget {
  const DompiMascot({
    super.key,
    this.mood = DompiMood.happy,
    this.size = AppSize.dompiCard,
    this.animate = true,
    this.semanticLabel,
    this.excludeFromSemantics = false,
  });

  final DompiMood mood;

  /// Lebar = tinggi (px). Lihat token `AppSize.dompi*`.
  final double size;

  /// `false` = tampil diam (tanpa bob & pop).
  final bool animate;

  /// Default: [DompiMood.defaultLabel].
  final String? semanticLabel;

  /// `true` kalau Dompi cuma hiasan (mis. di samping balon yang sudah dibaca).
  final bool excludeFromSemantics;

  @override
  State<DompiMascot> createState() => _DompiMascotState();
}

class _DompiMascotState extends State<DompiMascot> with TickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(vsync: this);
  late final AnimationController _pop = AnimationController(vsync: this, duration: AppDuration.pop, value: 1);
  bool _motion = false;
  bool _initialized = false;

  static final _popScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: AppMotion.popFrom, end: AppMotion.popOvershoot).chain(CurveTween(curve: Curves.easeOut)),
      weight: AppMotion.popRiseWeight,
    ),
    TweenSequenceItem(
      tween: Tween(begin: AppMotion.popOvershoot, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)),
      weight: AppMotion.popSettleWeight,
    ),
  ]);
  static final _popOpacity = CurveTween(curve: const Interval(0, AppMotion.popFadeEnd, curve: Curves.easeOut));

  // Setengah siklus: naik lalu (reverse) turun.
  Duration get _bobHalf =>
      (widget.mood == DompiMood.panic ? AppDuration.bobPanic : AppDuration.bob) ~/ 2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = !_initialized;
    _initialized = true;
    _syncMotion(playPop: first);
  }

  @override
  void didUpdateWidget(DompiMascot old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) _syncMotion(playPop: widget.animate);
    if (old.mood != widget.mood) {
      if (_motion) {
        _pop.forward(from: 0);
        if (_bob.duration != _bobHalf) _startBob();
      }
    }
  }

  void _syncMotion({required bool playPop}) {
    final motion = widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (motion == _motion && !playPop) return;
    _motion = motion;
    if (motion) {
      _startBob();
      if (playPop) _pop.forward(from: 0);
    } else {
      _bob
        ..stop()
        ..value = 0;
      _pop
        ..stop()
        ..value = 1;
    }
  }

  void _startBob() {
    _bob
      ..duration = _bobHalf
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mood = widget.mood;
    Widget svg = SvgPicture.asset(
      mood.asset,
      key: ValueKey(mood),
      width: widget.size,
      height: widget.size,
      excludeFromSemantics: true,
    );
    if (_motion) {
      svg = AnimatedBuilder(
        animation: Listenable.merge([_bob, _pop]),
        child: svg,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_bob.value);
          final tilt = (-1 + 2 * t) * AppMotion.bobTiltDeg * math.pi / 180;
          return Opacity(
            opacity: _popOpacity.transform(_pop.value),
            child: Transform.translate(
              offset: Offset(0, -AppMotion.bobLift * t),
              child: Transform.rotate(
                angle: tilt,
                child: Transform.scale(scale: _popScale.transform(_pop.value), child: child),
              ),
            ),
          );
        },
      );
    }
    if (widget.excludeFromSemantics) return ExcludeSemantics(child: svg);
    return Semantics(
      label: widget.semanticLabel ?? mood.defaultLabel,
      image: true,
      child: ExcludeSemantics(child: svg),
    );
  }
}
