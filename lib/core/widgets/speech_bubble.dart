import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'brutal_box.dart';

/// Balon chat Dompi: radius 18 18 18 4 (ekor kiri bawah), garis 2.5, bayangan M.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    super.key,
    this.text,
    this.child,
    this.color = AppColors.surface,
    this.style = AppText.bubble,
    this.tailRight = false,
  }) : assert(text != null || child != null, 'Isi text atau child');

  final String? text;

  /// Isi bebas (mis. judul + sub). Dipakai kalau [text] null.
  final Widget? child;
  final Color color;

  /// 13–15 / 800; default 14.
  final TextStyle style;

  /// `true` = ekor di kanan bawah (Dompi di kanan balon).
  final bool tailRight;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(AppRadius.bubble);
    const tail = Radius.circular(AppRadius.bubbleTail);
    return BrutalBox(
      color: color,
      border: AppStroke.medium,
      shadow: AppShadow.m,
      padding: AppSpace.bubble,
      borderRadius: BorderRadius.only(
        topLeft: r,
        topRight: r,
        bottomLeft: tailRight ? r : tail,
        bottomRight: tailRight ? tail : r,
      ),
      child: child ?? Text(text!, style: style),
    );
  }
}
