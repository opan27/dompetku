import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// Gradasi pudar di tepi list horizontal [child] selama list masih bisa
/// digeser ke arah itu (tanda "masih ada lanjutan"); hilang di ujung list.
class ScrollFade extends StatefulWidget {
  const ScrollFade({super.key, required this.child, this.color = AppColors.bg, this.width = AppSize.scrollFade});

  /// Scrollable horizontal (mis. ListView).
  final Widget child;

  /// Warna latar di belakang list (gradasi memudar ke warna ini).
  final Color color;
  final double width;

  @override
  State<ScrollFade> createState() => _ScrollFadeState();
}

class _ScrollFadeState extends State<ScrollFade> {
  bool _before = false, _after = false;

  bool _onMetrics(ScrollMetrics m) {
    if (m.axis != Axis.horizontal || !m.hasContentDimensions) return false;
    final before = m.pixels > m.minScrollExtent + 1;
    final after = m.pixels < m.maxScrollExtent - 1;
    if (before != _before || after != _after) {
      setState(() {
        _before = before;
        _after = after;
      });
    }
    return false;
  }

  Widget _fade(bool visible, {required bool left}) {
    final clear = widget.color.withValues(alpha: 0);
    return Positioned(
      top: 0,
      bottom: 0,
      left: left ? 0 : null,
      right: left ? null : 0,
      width: widget.width,
      child: IgnorePointer(
        child: AnimatedOpacity(
          key: Key(left ? 'scroll-fade-left' : 'scroll-fade-right'),
          opacity: visible ? 1 : 0,
          duration: AppDuration.select,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: left ? [widget.color, clear] : [clear, widget.color]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _onMetrics(n.metrics),
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) => _onMetrics(n.metrics),
            child: widget.child,
          ),
        ),
        _fade(_before, left: true),
        _fade(_after, left: false),
      ],
    );
  }
}
