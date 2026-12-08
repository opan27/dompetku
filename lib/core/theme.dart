import 'package:flutter/material.dart';

/// Warna gaya kartun (garis tebal + bayangan keras).
class C {
  static const ink = Color(0xFF111111);
  static const bg = Color(0xFFF3F7EA);
  static const green = Color(0xFF12892C);
  static const greenLight = Color(0xFF2DC653);
  static const yellow = Color(0xFFFFE14D);
  static const mint = Color(0xFFC9F2D0);
  static const peach = Color(0xFFFFDCC7);
  static const sky = Color(0xFFCFE6FF);
  static const lilac = Color(0xFFE4DBFF);
  static const pink = Color(0xFFFFD1E1);
  static const red = Color(0xFFFF6B6B);
  static const orange = Color(0xFFFF9F43);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Lexend',
    scaffoldBackgroundColor: C.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: C.green, surface: C.bg),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
  );
}

/// Kotak dengan garis hitam tebal dan bayangan tanpa blur.
class BrutalBox extends StatelessWidget {
  const BrutalBox({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.radius = 20,
    this.shadow = 5,
    this.border = 3,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final Color color;
  final double radius;
  final double shadow;
  final double border;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: C.ink, width: border),
        boxShadow: shadow == 0
            ? null
            : [BoxShadow(color: C.ink, offset: Offset(shadow, shadow), blurRadius: 0)],
      ),
      child: child,
    );
  }
}

/// Tombol yang "kepencet": bayangannya hilang dan tombol bergeser saat ditekan.
class BrutalButton extends StatefulWidget {
  const BrutalButton({
    super.key,
    required this.child,
    required this.onTap,
    this.color = C.green,
    this.height = 56,
    this.radius = 16,
    this.shadow = 5,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double height;
  final double radius;
  final double shadow;

  @override
  State<BrutalButton> createState() => _BrutalButtonState();
}

class _BrutalButtonState extends State<BrutalButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final s = _down ? 0.0 : widget.shadow;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap?.call();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: widget.height,
        transform: Matrix4.translationValues(widget.shadow - s, widget.shadow - s, 0),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: C.ink, width: 3),
          boxShadow: [BoxShadow(color: C.ink, offset: Offset(s, s), blurRadius: 0)],
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 17,
            color: widget.color == C.green ? Colors.white : C.ink,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Format rupiah: 4250000 -> "Rp 4.250.000".
String rupiah(int v, {bool sign = false}) {
  final s = v.abs().toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
      );
  final prefix = sign ? (v < 0 ? '−' : '+') : (v < 0 ? '−' : '');
  return '${prefix}Rp $s';
}
