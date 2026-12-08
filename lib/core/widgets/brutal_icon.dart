import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../tokens.dart';
import '../utils/color.dart';

/// Ikon garis gaya desain (stroke tebal, ujung bulat). Path diambil dari docs/design/*.html.
enum BrutalIcons {
  plus('M12 5v14M5 12h14'),
  back('M15 18l-6-6 6-6'),
  chevronRight('M9 6l6 6-6 6'),
  home('M3 11 12 4l9 7v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z'),
  stats('M4 20V10M10 20V4M16 20v-7M22 20H2'),
  target('M12 3a9 9 0 1 0 0.01 0zM12 8a4 4 0 1 0 0.01 0z'),
  user('M12 4a4 4 0 1 0 0.01 0zM4 21c1.5-4 4.5-6 8-6s6.5 2 8 6'),
  bell('M6 8a6 6 0 1 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21h4'),
  eye('M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0.01 0z'),
  scan('M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M7 12h10'),
  transfer('M7 7h13l-4-4M17 17H4l4 4');

  const BrutalIcons(this.path);
  final String path;
}

/// Gambar [BrutalIcons] dengan warna garis & isi dari token.
class BrutalIcon extends StatelessWidget {
  const BrutalIcon(
    this.icon, {
    super.key,
    this.size = AppSize.icon,
    this.color = AppColors.ink,
    this.fill,
    this.strokeWidth = 2.4,
  });

  final BrutalIcons icon;
  final double size;
  final Color color;
  final Color? fill;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final fillAttr = fill == null ? 'none' : colorToHex(fill!);
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
        '<path d="${icon.path}" fill="$fillAttr" stroke="${colorToHex(color)}" '
        'stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round"/></svg>';
    return ExcludeSemantics(
      child: SvgPicture.string(svg, width: size, height: size),
    );
  }
}
