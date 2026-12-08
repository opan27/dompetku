/// Format rupiah: 4250000 -> "Rp 4.250.000". Uang selalu `int`.
String rupiah(int v, {bool sign = false}) {
  final s = v.abs().toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
      );
  final prefix = sign ? (v < 0 ? '−' : '+') : (v < 0 ? '−' : '');
  return '${prefix}Rp $s';
}
