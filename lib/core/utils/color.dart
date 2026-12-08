import 'dart:ui';

/// Ubah string hex dari DB ("#FFDCC7" / "FFDCC7") jadi [Color].
Color colorFromHex(String h) => Color(int.parse('FF${h.replaceFirst('#', '')}', radix: 16));

/// Ubah [Color] jadi "#RRGGBB" (dipakai untuk SVG inline).
String colorToHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
