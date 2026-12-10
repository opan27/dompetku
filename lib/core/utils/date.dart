// Format tanggal singkat Bahasa Indonesia tanpa intl (aman dipakai di
// lapisan data & unit test tanpa initializeDateFormatting).

/// Nama bulan singkat: indeks 1 = "Jan" … 12 = "Des".
const bulanSingkat = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

/// Tanggal singkat lokal: `28 Nov`, atau `28 Nov 2026` jika [withYear].
String tanggalSingkat(DateTime d, {bool withYear = false}) {
  d = d.toLocal();
  final s = '${d.day} ${bulanSingkat[d.month]}';
  return withYear ? '$s ${d.year}' : s;
}
