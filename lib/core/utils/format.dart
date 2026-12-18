/// Format rupiah: 4250000 -> "Rp 4.250.000". Uang selalu `int`.
String rupiah(int v, {bool sign = false}) {
  // Nol tidak diberi tanda walau [sign] true.
  final prefix = v < 0 ? '−' : (sign && v > 0 ? '+' : '');
  return '${prefix}Rp ${ribuan(v.abs())}';
}

/// Angka bertitik ribuan TANPA "Rp", khusus tampilan ala kertas struk
/// (kolom harga, "3 × 3.500"): 10500 -> "10.500", -2000 -> "−2.000".
/// Selain itu pakai [rupiah].
String ribuan(int v, {bool sign = false}) {
  final s = v.abs().toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
      );
  final prefix = v < 0 ? '−' : (sign && v > 0 ? '+' : '');
  return '$prefix$s';
}

/// Nominal ringkas untuk label sempit (mis. label batang grafik Statistik):
/// 850000 -> "850rb", 3120000 -> "3,1jt", 1250000000 -> "1,3M". Tanpa "Rp";
/// pakai [rupiah] untuk nilai lengkap (tooltip/semantics).
String rupiahShort(int v) {
  final a = v.abs();
  final sign = v < 0 ? '−' : '';
  String tenths(int unit, String suffix) {
    final t = (a * 10 + unit ~/ 2) ~/ unit;
    final whole = t ~/ 10, frac = t % 10;
    return '$sign${frac == 0 ? whole : '$whole,$frac'}$suffix';
  }

  if (a < 1000) return '$sign$a';
  if (a < 999500) return '$sign${(a + 500) ~/ 1000}rb';
  if (a < 999950000) return tenths(1000000, 'jt');
  return tenths(1000000000, 'M');
}
