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
  eyeOff('M3 3l18 18M10.6 5.1A10.4 10.4 0 0 1 12 5c6.5 0 10 7 10 7a17.6 17.6 0 0 1-3.1 3.9M6.6 6.6C3.8 8.4 2 12 2 12s3.5 7 10 7a9.8 9.8 0 0 0 5.4-1.6M9.9 9.9a3 3 0 0 0 4.2 4.2'),
  scan('M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M7 12h10'),
  transfer('M7 7h13l-4-4M17 17H4l4 4'),

  // Ikon menu Akun (docs/design/12-akun.html).
  wallet('M3 7h18v13H3zM3 7l3-3h12l3 3M15 13.5h2'),
  grid('M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z'),
  backup('M7 18a5 5 0 1 1 .8-9.9A6 6 0 0 1 19 9a4.5 4.5 0 0 1-1 9zM12 11v6M9 14l3-3 3 3'),
  history('M12 3a9 9 0 1 0 0.01 0zM12 7v5l3 3'),
  lock('M5 11h14v10H5zM8 11V7a4 4 0 0 1 8 0v4'),
  fingerprint('M12 11v3M8.5 8.5a5 5 0 0 1 8.5 3.5c0 3-1 5-2 7M7 12c0 2.5.5 4.5 1.5 6.5'),
  bolt('M13 2L4 14h7l-1 8 9-12h-7z'),
  moon('M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z'),
  download('M12 3v12M7 10l5 5 5-5M4 21h16'),
  calendar('M4 5h16v16H4zM4 10h16M8 3v4M16 3v4'),
  people('M9 7a4 4 0 1 0 0.01 0zM2 21c1-4 4-6 7-6s6 2 7 6M17 8a3 3 0 1 0 0.01 0zM18 15c2 .5 3.5 2.5 4 5'),

  // Ikon kategori default (docs/design/03-catat.html).
  food('M5 3v8a2 2 0 0 0 4 0V3M7 13v8M17 3c-2 2-2 6 0 8v10'),
  transport('M5 17h14M6 17l1.5-6h9L18 17M8 11l1-4h6l1 4M7 20a1 1 0 1 0 0-2M17 20a1 1 0 1 0 0-2'),
  rent('M3 11 12 4l9 7v9H3z'),
  wifi('M2 9a15 15 0 0 1 20 0M5 12.5a10 10 0 0 1 14 0M8.5 16a5 5 0 0 1 7 0M12 19.5h.01'),
  coffee('M4 8h13v5a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5zM17 9h2a2 2 0 0 1 0 4h-2'),
  bag('M5 7h14l-1 13H6zM9 7a3 3 0 0 1 6 0'),
  gift('M4 11h16v10H4zM3 7h18v4H3zM12 7v14M12 7c-2-4-6-3-5 0M12 7c2-4 6-3 5 0'),
  health('M12 20s-7-4.5-9-9a4.5 4.5 0 0 1 9-3 4.5 4.5 0 0 1 9 3c-2 4.5-9 9-9 9z'),
  book('M4 5a2 2 0 0 1 2-2h14v16H6a2 2 0 0 0-2 2zM4 21V5M8 7h8'),
  bill('M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6'),

  // Aksi umum.
  trash('M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3'),
  search('M11 4a7 7 0 1 0 0.01 0zM20 20l-3.5-3.5'),
  close('M6 6l12 12M18 6L6 18'),
  grip('M9 6h.01M15 6h.01M9 12h.01M15 12h.01M9 18h.01M15 18h.01'),
  chevronDown('M6 9l6 6 6-6'),

  // Tempel dari clipboard (papan klip).
  paste('M9 3h6v4H9zM9 5H5v16h14V5h-4M9 12h6M9 16h4'),

  // Sumber foto scan struk.
  camera('M3 8h4l2-3h6l2 3h4v12H3zM12 10a3.5 3.5 0 1 0 0.01 0z'),
  image('M4 4h16v16H4zM4 16l5-5 4 4 3-3 4 4M15.5 8.5h.01'),

  // Scan struk pintar (docs/design/13-review-struk.html, 14-detail-struk.html).
  receipt('M6 2h12v20l-2-1.5-2 1.5-2-1.5-2 1.5-2-1.5L6 22zM9 7h6M9 11h6M9 15h4'),
  edit('M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z'),
  check('M5 12.5l4.5 4.5L19 7.5'),
  warning('M12 8v5M12 17h.01M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z'),
  photo('M3 6a3 3 0 0 1 3-3h12a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3zM9 7a2 2 0 1 0 0.01 0zM21 15l-5-5L5 21');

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
    this.strokeWidth = AppStroke.icon,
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
