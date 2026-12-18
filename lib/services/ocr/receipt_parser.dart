// Parser teks struk hasil OCR (fungsi murni) — PRD §7 "Scan struk", T-32.
import '../amount_text.dart';

/// Hasil scan struk untuk mengisi form Catat.
class ReceiptScanResult {
  const ReceiptScanResult({this.total, this.merchant, required this.rawText});

  /// Total belanja dalam rupiah; null kalau tidak ketemu.
  final int? total;

  /// Nama toko; null kalau tidak ketemu.
  final String? merchant;

  /// Teks OCR mentah (per baris) — untuk debug / ditampilkan kalau perlu.
  final String rawText;

  @override
  String toString() => 'ReceiptScanResult(total: $total, merchant: $merchant)';
}

/// Satu baris OCR beserta posisinya (piksel gambar).
class OcrLine {
  const OcrLine(this.text, {required this.left, required this.top, required this.bottom});

  final String text;
  final double left;
  final double top;
  final double bottom;

  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
}

/// Susun ulang baris OCR jadi baris struk. ML Kit sering memisahkan kolom
/// label ("TOTAL", "TUNAI") dan kolom angka jadi blok berbeda; baris yang
/// sejajar vertikal (selisih titik tengah < ½ tinggi baris) digabung kiri→kanan.
String joinOcrLines(List<OcrLine> lines) {
  final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));
  final rows = <List<OcrLine>>[];
  for (final l in sorted) {
    if (rows.isNotEmpty) {
      final row = rows.last;
      final ref = row.first;
      final tol = (ref.height < l.height ? ref.height : l.height) / 2;
      if ((l.centerY - ref.centerY).abs() < tol) {
        row.add(l);
        continue;
      }
    }
    rows.add([l]);
  }
  return rows.map((r) {
    r.sort((a, b) => a.left.compareTo(b.left));
    return r.map((l) => l.text.trim()).join('  ');
  }).join('\n');
}

// ─── Total ───────────────────────────────────────────────────────────────

/// Kata di baris yang membuatnya BUKAN total (uang dibayar, kembalian,
/// diskon, pajak, jumlah barang, poin, nomor telepon/NPWP).
final _notTotal = RegExp(
  r'\b(TUNAI|KEMBALI|KEMBALIAN|CASH|CHANGE|DISC|DISKON|HEMAT|POTONGAN|PPN|DPP|PAJAK|TAX|ITEM|ITEMS|QTY|POIN|POINT|VOUCHER|TELP|TLP|TELEPON|PHONE|HP|WA|NPWP)\b',
);

/// Baris uang yang dibayar pelanggan — tidak boleh jadi total cadangan.
final _paid = RegExp(r'\b(TUNAI|KEMBALI|KEMBALIAN|CASH|CHANGE|BAYAR|DIBAYAR|UANG)\b');

/// Baris yang tidak boleh jadi kandidat cadangan sama sekali.
final _noFallback = RegExp(r'\b(TELP|TLP|TELEPON|PHONE|HP|WA|NPWP|NO|KODE|ID)\b');

/// Skor kata kunci total; makin tinggi makin diyakini.
int _totalScore(String up) {
  if (_notTotal.hasMatch(up)) return 0;
  if (RegExp(r'\bGRAND\s*TOTAL\b').hasMatch(up)) return 100;
  if (RegExp(r'\bTOTAL\s+(BAYAR|BELANJA|HARGA|TAGIHAN|PEMBAYARAN|AKHIR)\b').hasMatch(up)) return 90;
  if (RegExp(r'\bHARGA\s+JUAL\b').hasMatch(up)) return 85; // Indomaret
  if (RegExp(r'\bSUB\s*TOTAL\b').hasMatch(up)) return 50;
  if (RegExp(r'\bTOTAL\b').hasMatch(up)) return 80;
  if (RegExp(r'\bJUMLAH\b').hasMatch(up)) return 70;
  return 0;
}

final _moneyInLine = RegExp('(?<![\\d.,])((?:Rp\\.?|IDR)\\s*)?$amountNumberPattern', caseSensitive: false);

class _Money {
  _Money(this.value, this.formatted);
  final int value;

  /// Punya pemisah ribuan atau awalan Rp — lebih mungkin uang daripada
  /// nomor/kode/jam.
  final bool formatted;
}

const _minTotal = 100;
const _maxTotal = 100000000;

List<_Money> _moneys(String line) {
  final out = <_Money>[];
  for (final m in _moneyInLine.allMatches(line)) {
    // Bagian jam/tanggal (14:30, 10/12/2026) dilewati.
    final before = m.start > 0 ? line[m.start - 1] : '';
    final after = m.end < line.length ? line[m.end] : '';
    if (before == ':' || before == '/' || after == ':' || after == '/') continue;
    final v = amountFromIntegerPart(m.group(2)!);
    if (v == null || v < _minTotal || v > _maxTotal) continue;
    out.add(_Money(v, m.group(1) != null || RegExp(r'[.,]\d{3}').hasMatch(m.group(2)!)));
  }
  return out;
}

bool _hasLetters(String s) => RegExp(r'[A-Za-z]{2,}').hasMatch(s.replaceAll(RegExp(r'\b(Rp|IDR)\b', caseSensitive: false), ''));

int? _findTotal(List<String> lines) {
  int? best;
  var bestScore = 0;
  for (var i = 0; i < lines.length; i++) {
    final up = lines[i].toUpperCase();
    final score = _totalScore(up);
    if (score == 0) continue;
    var ms = _moneys(lines[i]);
    // Label & angka beda baris: ambil baris berikutnya kalau isinya angka saja.
    if (ms.isEmpty && i + 1 < lines.length && !_hasLetters(lines[i + 1])) {
      ms = _moneys(lines[i + 1]);
    }
    if (ms.isEmpty) continue;
    // Angka paling kanan (kolom harga), utamakan yang berformat uang.
    final formatted = ms.where((m) => m.formatted).toList();
    final v = (formatted.isNotEmpty ? formatted : ms).last.value;
    if (score > bestScore || (score == bestScore && v > best!)) {
      best = v;
      bestScore = score;
    }
  }
  if (best != null) return best;

  // Cadangan: angka berformat uang terbesar yang bukan tunai/kembalian.
  int? max;
  for (final line in lines) {
    final up = line.toUpperCase();
    if (_paid.hasMatch(up) || _noFallback.hasMatch(up)) continue;
    for (final m in _moneys(line)) {
      if (m.formatted && (max == null || m.value > max)) max = m.value;
    }
  }
  return max;
}

// ─── Nama toko ───────────────────────────────────────────────────────────

/// Merek waralaba yang nama tokonya tidak selalu di baris pertama
/// (mis. struk Indomaret diawali "PT. INDOMARCO PRISMATAMA").
const receiptBrands = {
  'INDOMARET': 'Indomaret',
  'INDOMARCO': 'Indomaret',
  'ALFAMIDI': 'Alfamidi',
  'ALFAMART': 'Alfamart',
  'SUMBER ALFARIA': 'Alfamart',
  'LAWSON': 'Lawson',
  'CIRCLE K': 'Circle K',
  'FAMILYMART': 'FamilyMart',
  'FAMILY MART': 'FamilyMart',
  'SUPERINDO': 'Superindo',
};

final _addressLike = RegExp(
  r'\b(JL|JLN|JALAN|GG|GANG|RT|RW|KEL|KEC|KAB|KOTA|BLOK|RUKO|NO|TELP|TLP|HP|WA|NPWP|KODE POS)\b\.?',
);
final _dateLike = RegExp(r'\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|\d{1,2}:\d{2}');
final _headerWords = RegExp(r'\b(STRUK|NOTA|KASIR|CASHIER|RECEIPT|INVOICE|SELAMAT|WELCOME|TERIMA KASIH|BON)\b');

String? _findMerchant(List<String> lines) {
  final head = lines.take(8).toList();
  for (final line in head) {
    final up = line.toUpperCase();
    for (final e in receiptBrands.entries) {
      if (up.contains(e.key)) return e.value;
    }
  }
  for (final line in head) {
    final up = line.toUpperCase();
    final letters = RegExp(r'[A-Za-z]').allMatches(line).length;
    final nonSpace = line.replaceAll(RegExp(r'\s'), '').length;
    if (letters < 3 || letters * 2 < nonSpace) continue;
    if (_addressLike.hasMatch(up) || _dateLike.hasMatch(line) || _headerWords.hasMatch(up)) continue;
    if (_totalScore(up) > 0 || _moneys(line).isNotEmpty) continue;
    final clean = line.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[\s\-=*#:.,]+|[\s\-=*#:,]+$'), '');
    if (clean.length >= 3) return clean;
  }
  return null;
}

/// Ambil total & nama toko dari teks struk (baris dipisah `\n`).
///
/// Total: baris berkata kunci (GRAND TOTAL > TOTAL BAYAR/BELANJA > HARGA JUAL
/// > TOTAL > JUMLAH > SUBTOTAL); baris TUNAI/KEMBALI/DISKON/PPN/ITEM tidak
/// pernah dihitung total. Tanpa kata kunci → angka berformat uang terbesar
/// yang bukan tunai/kembalian. Format: "Rp 25.000", "25.000", "25,000",
/// "25.000,00".
ReceiptScanResult parseReceiptText(String text) {
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  return ReceiptScanResult(total: _findTotal(lines), merchant: _findMerchant(lines), rawText: text);
}
