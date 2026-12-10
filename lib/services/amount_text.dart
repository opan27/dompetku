// Membaca nominal rupiah dari teks (struk OCR & notifikasi). Hasil selalu int.

/// Angka uang: ribuan dengan pemisah `.`/`,` (25.000, 100,000, 1.250.000)
/// atau digit polos, diikuti desimal 1–2 digit opsional (,00 / .00).
/// Grup 1 = bagian bulat, grup 2 = desimal.
const amountNumberPattern = r'(\d{1,3}(?:[.,]\d{3})+|\d+)(?:[.,](\d{1,2}))?(?!\d)';

/// Ubah bagian bulat (grup 1 [amountNumberPattern]) jadi int rupiah.
/// Desimal tidak dipakai (dibuang, bukan dibulatkan). null kalau terlalu besar.
int? amountFromIntegerPart(String integerPart) {
  final digits = integerPart.replaceAll(RegExp(r'[.,]'), '');
  if (digits.length > 13) return null; // > 9,9 triliun: pasti bukan nominal
  return int.tryParse(digits);
}

/// Baca satu token nominal, mis. "Rp 25.000", "25,000", "25.000,00",
/// "IDR 100,000.00", "150000". null kalau bukan angka uang.
int? parseAmountToken(String token) {
  final m = RegExp('^\\s*(?:Rp\\.?|IDR)?\\s*$amountNumberPattern\\s*\$', caseSensitive: false)
      .firstMatch(token);
  if (m == null) return null;
  return amountFromIntegerPart(m.group(1)!);
}
