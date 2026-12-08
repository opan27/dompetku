/// Format rupiah: 4250000 -> "Rp 4.250.000". Uang selalu `int`.
String rupiah(int v, {bool sign = false}) {
  final s = v.abs().toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
      );
  // Nol tidak diberi tanda walau [sign] true.
  final prefix = v < 0 ? '−' : (sign && v > 0 ? '+' : '');
  return '${prefix}Rp $s';
}
