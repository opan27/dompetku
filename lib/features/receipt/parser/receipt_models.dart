// Model hasil parser struk pintar (T-45). Murni Dart: tanpa Flutter/DB.
// Uang selalu int rupiah.

/// Satu potongan teks OCR berposisi (satu TextLine ML Kit), koordinat piksel.
class OcrElement {
  const OcrElement(
    this.text, {
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    this.confidence,
  });

  final String text;
  final double left, top, right, bottom;

  /// 0..1 dari ML Kit; null kalau platform tidak memberi nilai.
  final double? confidence;

  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;

  @override
  String toString() => 'OcrElement($text @ $left,$top-$right,$bottom)';
}

/// Batas harga wajar per baris item (di luar ini → "CEK").
const minReasonablePrice = 100;
const maxReasonablePrice = 20000000;

/// Ambang confidence; di bawah ini item ditandai "CEK" di UI.
const lowConfidenceThreshold = 0.8;

class ParsedItem {
  const ParsedItem({
    required this.name,
    this.qty = 1,
    required this.unitPrice,
    this.discount = 0,
    required this.lineTotal,
    this.confidence = 1,
  });

  final String name;
  final int qty;
  final int unitPrice;

  /// Diskon khusus item ini (>= 0), sudah dikurangkan dari [lineTotal].
  final int discount;

  /// qty × unitPrice − discount (kalau angka di struk tidak cocok, nilai
  /// yang tercetak dipakai dan item ditandai rendah).
  final int lineTotal;

  /// 0..1.
  final double confidence;

  bool get lowConfidence =>
      confidence < lowConfidenceThreshold ||
      unitPrice < minReasonablePrice ||
      lineTotal <= 0 ||
      lineTotal > maxReasonablePrice ||
      RegExp('[A-Za-z]').allMatches(name).length < 3;

  ParsedItem copyWith({String? name, int? qty, int? unitPrice, int? discount, int? lineTotal, double? confidence}) =>
      ParsedItem(
        name: name ?? this.name,
        qty: qty ?? this.qty,
        unitPrice: unitPrice ?? this.unitPrice,
        discount: discount ?? this.discount,
        lineTotal: lineTotal ?? this.lineTotal,
        confidence: confidence ?? this.confidence,
      );

  @override
  String toString() =>
      'ParsedItem($name, $qty x $unitPrice - $discount = $lineTotal, conf ${confidence.toStringAsFixed(2)})';
}

class ParsedReceipt {
  const ParsedReceipt({
    this.merchant,
    this.purchasedAt,
    this.hasTime = false,
    this.paymentMethod,
    this.items = const [],
    this.subtotal,
    this.discount = 0,
    this.tax = 0,
    this.taxIncluded = false,
    this.total,
    this.rawText = '',
  });

  /// Hasil kosong (OCR gagal / tidak ada teks).
  static const empty = ParsedReceipt();

  final String? merchant;
  final DateTime? purchasedAt;

  /// true kalau jam ikut terbaca (purchasedAt bukan tengah malam buatan).
  final bool hasTime;

  /// UPPERCASE: TUNAI, DEBIT, KREDIT, QRIS, BCA, BRI, MANDIRI, GOPAY, OVO, ...
  final String? paymentMethod;
  final List<ParsedItem> items;
  final int? subtotal;

  /// Diskon tingkat struk saja (diskon per item ada di [ParsedItem.discount]).
  final int discount;

  /// PPN + service/pajak lain. 0 kalau [taxIncluded].
  final int tax;

  /// Pajak sudah termasuk dalam harga (subtotal − diskon == TOTAL).
  final bool taxIncluded;
  final int? total;
  final String rawText;

  /// Σ lineTotal semua item.
  int get itemsTotal => items.fold(0, (s, i) => s + i.lineTotal);

  @override
  String toString() =>
      'ParsedReceipt(merchant: $merchant, at: $purchasedAt, pay: $paymentMethod, items: ${items.length}, '
      'subtotal: $subtotal, discount: $discount, tax: $tax${taxIncluded ? ' (incl)' : ''}, total: $total)';
}
