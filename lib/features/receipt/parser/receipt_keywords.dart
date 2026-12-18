// Kata kunci baris struk: ringkasan, baris yang diabaikan, metode bayar,
// tanggal & jam. Semua fungsi menerima teks UPPERCASE kecuali disebut lain.

/// Kata pada baris uang yang dibayar pelanggan / kembalian → bukan item/total.
final _paid = RegExp(r'\b(TUNAI|CASH|BAYAR|DIBAYAR|KEMBALI|KEMBALIAN|CHANGE|UANG)\b');
final _paidStrict = RegExp(r'\b(TUNAI|CASH|KEMBALI|KEMBALIAN|CHANGE|UANG)\b');

/// "T0TAL" (O dibaca 0) tetap dikenali.
const _t = r'T[O0]T[A4]L';

final _subtotal = RegExp('\\bSUB\\s*-?\\s*$_t\\b|\\bHARGA\\s+JUAL\\b|^$_t\\s+HARGA\\s+JUAL\\b');
// Diskon & pajak harus di AWAL label supaya "Paket Hemat" / "Promo Ayam"
// tetap dianggap item.
final _discount = RegExp(r'^[^A-Z]*(TOTAL\s+|ANDA\s+)?(DISKON|DISC|DISCOUNT|POTONGAN|POT|HEMAT|VOUCHER|VOUCER|PROMO)\b');
final _discountWord = RegExp(r'\b(DISKON|DISC|DISCOUNT|POTONGAN|HEMAT|VOUCHER|PROMO)\b');
final _tax = RegExp(r'^[^A-Z]*(TOTAL\s+)?(PPN|PAJAK|TAX|PB\s?1|SERVICE|SERVIS|SVC|SC)\b|\bPPN\b');
final _taxIncluded = RegExp(r'\b(TERMASUK|INCL|INCLUDE|INCLUDED|INKLUSIF)\b');
final _countLabel = RegExp(r'\b(ITEM|ITEMS|QTY|BARANG|JML\s+ITEM)\b');

bool isPaidLine(String up) => _paid.hasMatch(up);
bool isSubtotalLine(String up) => _subtotal.hasMatch(up);
bool isDiscountLine(String up) => _discount.hasMatch(up);

/// Ada kata diskon di mana saja (dipakai bersama nominal negatif).
bool mentionsDiscount(String up) => _discountWord.hasMatch(up);
bool isTaxLine(String up) => _tax.hasMatch(up);
bool mentionsTaxIncluded(String up) => _taxIncluded.hasMatch(up);

/// Skor kata kunci TOTAL; 0 = bukan baris total.
int totalScore(String up) {
  if (_paidStrict.hasMatch(up) || _countLabel.hasMatch(up)) return 0;
  if (RegExp('\\bGRAND\\s*$_t\\b').hasMatch(up)) return 100;
  if (RegExp('\\b$_t\\s+(BAYAR|BELANJA|HARGA|TAGIHAN|PEMBAYARAN|AKHIR|NETTO|NET)\\b').hasMatch(up)) return 90;
  if (RegExp('\\b$_t\\b').hasMatch(up)) return 80;
  if (RegExp(r'\bJUMLAH\b').hasMatch(up) && !_paid.hasMatch(up)) return 70;
  return 0;
}

/// Nomor telepon (0812-3456-7890, 021 555 1234, +62...).
final _phone = RegExp(r'(\+62|\b0\d{2,4})[\s.-]?\d{3,4}[\s.-]?\d{3,5}\b');

final _ignored = RegExp(
  r'\b(NPWP|TELP|TLP|TELEPON|PHONE|FAX|KASIR|CASHIER|KSR|STRUK|NOTA|NO|TRX|TRANSAKSI|INVOICE|BILL|BON|'
  r'TERIMA\s*KASIH|THANK|THANKS|DPP|POIN|POINT|POINTS|MEMBER|SALDO|KRITIK|SARAN|LAYANAN|KONSUMEN|CUSTOMER|'
  r'WWW|HTTP|HTTPS|EMAIL|PEMBULATAN|ROUNDING|MEJA|TABLE|PAX|ORDER|WAITER|PELAYAN|SHIFT|TGL|TANGGAL|JAM|WAKTU|'
  r'DATE|TIME|APPROVAL|APPR|TID|MID|REF|BATCH|TRACE|KARTU|CARD|SIMPAN|LUNAS|BUKTI)\b|\.COM\b|'
  r'\b(ITEM|ITEMS|QTY)\b',
);

final _address = RegExp(r'\b(JL|JLN|JALAN|GG|GANG|RT|RW|KEL|KEC|KAB|KOTA|BLOK|RUKO|KODE\s+POS|KM|KOMPLEK|PERUM)\b\.?');

/// Baris yang tidak pernah jadi item (alamat, telepon, kasir, nomor struk,
/// terima kasih, dst.). [text] = teks asli.
bool isIgnoredLine(String up, String text) =>
    _ignored.hasMatch(up) ||
    _address.hasMatch(up) ||
    _phone.hasMatch(text) ||
    (RegExp(r'\b(HP|WA|WHATSAPP)\b').hasMatch(up) && RegExp(r'\d{6,}').hasMatch(text.replaceAll(RegExp(r'[\s.-]'), '')));

bool isAddressLine(String up) => _address.hasMatch(up);

/// Kata penyerta di baris metode bayar (bukan nama barang).
const _paymentFiller = {'KARTU', 'CARD', 'NON', 'EDC', 'VIA', 'PEMBAYARAN', 'BAYAR', 'METODE', 'PAYMENT', 'DEBET'};

// ─── Metode bayar ────────────────────────────────────────────────────────

/// Bank & e-wallet → nama baku. Urutan penting: yang lebih panjang dulu.
const _issuers = <String, String>{
  'SHOPEE PAY': 'SHOPEEPAY',
  'SHOPEEPAY': 'SHOPEEPAY',
  'LINK AJA': 'LINKAJA',
  'LINKAJA': 'LINKAJA',
  'GO-PAY': 'GOPAY',
  'GOPAY': 'GOPAY',
  'OVO': 'OVO',
  'DANA': 'DANA',
  'BCA': 'BCA',
  'BRI': 'BRI',
  'BNI': 'BNI',
  'MANDIRI': 'MANDIRI',
  'CIMB': 'CIMB',
  'PERMATA': 'PERMATA',
  'BSI': 'BSI',
  'BTN': 'BTN',
  'DANAMON': 'DANAMON',
  'JAGO': 'JAGO',
  'SEABANK': 'SEABANK',
  'JENIUS': 'JENIUS',
  'OCBC': 'OCBC',
  'MEGA': 'MEGA',
};

/// Metode bayar dari satu baris + prioritasnya (lebih tinggi = lebih spesifik).
({String method, int priority})? paymentIn(String up) {
  for (final e in _issuers.entries) {
    if (RegExp('\\b${RegExp.escape(e.key)}\\b').hasMatch(up)) return (method: e.value, priority: 4);
  }
  if (RegExp(r'\bQRIS\b').hasMatch(up)) return (method: 'QRIS', priority: 3);
  if (RegExp(r'\b(KREDIT|CREDIT)\b').hasMatch(up)) return (method: 'KREDIT', priority: 2);
  if (RegExp(r'\b(DEBIT|DEBET)\b').hasMatch(up)) return (method: 'DEBIT', priority: 2);
  if (RegExp(r'\b(TUNAI|CASH)\b').hasMatch(up)) return (method: 'TUNAI', priority: 1);
  return null;
}

/// true kalau semua kata di baris adalah kata metode bayar ("DEBIT BCA",
/// "QRIS", "KARTU KREDIT") → bukan item.
bool isPaymentOnlyLine(String up) {
  final words = RegExp(r'[A-Z][A-Z-]*').allMatches(up).map((m) => m[0]!).toList();
  if (words.isEmpty) return false;
  return words.every((w) => _paymentFiller.contains(w) || paymentIn(w) != null || w == 'PAY' || w == 'AJA' || w == 'LINK' || w == 'SHOPEE');
}

// ─── Tanggal & jam ───────────────────────────────────────────────────────

const _months = {
  'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MEI': 5, 'MAY': 5, 'JUN': 6, 'JUL': 7, //
  'AGU': 8, 'AGT': 8, 'AUG': 8, 'SEP': 9, 'OKT': 10, 'OCT': 10, 'NOV': 11, 'DES': 12, 'DEC': 12,
};

final _dmy = RegExp(r'(?<![\d.,/])(\d{1,2})[/.-](\d{1,2})[/.-](\d{4}|\d{2})(?![\d/])');
final _ymd = RegExp(r'(?<![\d.,/])(\d{4})[/.-](\d{1,2})[/.-](\d{1,2})(?![\d/])');
final _dMonY = RegExp(r'(?<!\d)(\d{1,2})[\s-]+([A-Z]{3})[A-Z]*\.?[\s-]+(\d{4}|\d{2})(?!\d)');
final _time = RegExp(r'(?<![\d.,:])([01]?\d|2[0-3]):([0-5]\d)(?::([0-5]\d))?(?![\d:])');

DateTime? _date(int y, int m, int d) {
  if (y < 100) y += 2000;
  if (y < 2000 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) return null;
  final dt = DateTime(y, m, d);
  return dt.month == m && dt.day == d ? dt : null;
}

/// Tanggal pertama di baris (format Indonesia hari/bulan/tahun).
DateTime? dateIn(String up) {
  final iso = _ymd.firstMatch(up);
  if (iso != null) {
    final d = _date(int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!));
    if (d != null) return d;
  }
  final m = _dmy.firstMatch(up);
  if (m != null) {
    final d = _date(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
    if (d != null) return d;
  }
  final t = _dMonY.firstMatch(up);
  if (t != null) {
    final month = _months[t[2]];
    if (month != null) return _date(int.parse(t[3]!), month, int.parse(t[1]!));
  }
  return null;
}

/// Jam pertama di baris (HH:MM), null kalau tidak ada.
({int hour, int minute})? timeIn(String text) {
  final m = _time.firstMatch(text);
  if (m == null) return null;
  return (hour: int.parse(m[1]!), minute: int.parse(m[2]!));
}
