// Pecah satu baris struk jadi token & baca harga/qty format Indonesia.
import '../../../services/amount_text.dart' show amountFromIntegerPart;

enum TokenKind { word, money, qtyMark, qty, currency }

class LineToken {
  const LineToken(
    this.raw,
    this.kind, {
    this.value,
    this.formatted = false,
    this.negative = false,
    this.ocrFixed = false,
  });

  final String raw;
  final TokenKind kind;

  /// money: nominal rupiah; qty: jumlah barang.
  final int? value;

  /// Punya pemisah ribuan atau awalan Rp → hampir pasti uang.
  final bool formatted;

  /// Ditulis "-2.000" / "(2.000)" / "2.000-".
  final bool negative;

  /// Huruf O dibaca sebagai 0 (koreksi OCR) → confidence turun.
  final bool ocrFixed;

  bool get isMoney => kind == TokenKind.money;

  /// Bilangan bulat kecil tanpa pemisah (kandidat qty).
  bool get isPlainSmallInt => isMoney && !formatted && !negative && RegExp(r'^\d{1,2}$').hasMatch(raw);

  @override
  String toString() => '$kind($raw${value != null ? '=$value' : ''})';
}

final _money = RegExp(r'^([-(])?(\d{1,3}(?:[.,]\d{3})+|\d+)(?:[.,](\d{1,2}))?\)?(-)?$');
final _moneyWithO = RegExp(r'^[-(]?[\dOo]{1,3}(?:[.,][\dOo]{3})+\)?$');

/// Rapikan pola qty & Rp supaya tiap bagian jadi token terpisah:
/// "3x3.500" → "3 x 3.500", "2X" → "2 x", "Rp12.900" → "Rp 12.900".
String _normalize(String line) => line
    .replaceAll('×', 'x')
    .replaceAllMapped(RegExp(r'\b(Rp\.?|IDR)\s*(?=\d)', caseSensitive: false), (m) => '${m[1]} ')
    .replaceAllMapped(RegExp(r'(\d)\s*[xX@*]\s*(?=(?:Rp\.?\s*)?\d)'), (m) => '${m[1]} x ')
    .replaceAllMapped(RegExp(r'(\d)\s*@'), (m) => '${m[1]} @')
    .replaceAllMapped(RegExp(r'(\d)[.,]-(?=\s|$)'), (m) => m[1]!);

/// Ubah satu baris jadi token.
List<LineToken> tokenizeLine(String line) {
  final out = <LineToken>[];
  var afterCurrency = false;
  for (final raw in _normalize(line).split(RegExp(r'\s+'))) {
    if (raw.isEmpty) continue;
    final t = _classify(raw, afterCurrency);
    afterCurrency = t.kind == TokenKind.currency;
    out.add(t);
  }
  return out;
}

LineToken _classify(String raw, bool afterCurrency) {
  final low = raw.toLowerCase();
  if (low == 'x' || low == '@') return LineToken(raw, TokenKind.qtyMark);
  if (RegExp(r'^(rp\.?|idr)$').hasMatch(low)) return LineToken(raw, TokenKind.currency);
  final q = RegExp(r'^(?:x(\d{1,3})|(\d{1,3})x)$').firstMatch(low);
  if (q != null) {
    final v = int.parse(q[1] ?? q[2]!);
    if (v > 0) return LineToken(raw, TokenKind.qty, value: v);
  }
  var text = raw;
  var fixed = false;
  if (!_money.hasMatch(text) && _moneyWithO.hasMatch(text) && RegExp(r'\d').hasMatch(text)) {
    text = text.replaceAll(RegExp('[Oo]'), '0');
    fixed = true;
  }
  final m = _money.firstMatch(text);
  if (m != null) {
    final v = amountFromIntegerPart(m[2]!);
    if (v != null) {
      return LineToken(
        raw,
        TokenKind.money,
        value: v,
        formatted: afterCurrency || RegExp(r'[.,]\d{3}').hasMatch(m[2]!),
        negative: m[1] != null || m[4] != null,
        ocrFixed: fixed,
      );
    }
  }
  return LineToken(raw, TokenKind.word);
}

/// Token uang paling kanan di baris (abaikan penanda 1 huruf di ujung,
/// mis. "10.500 A" / "10.500 *"). -1 kalau tidak ada.
int lastMoneyIndex(List<LineToken> tokens) {
  for (var i = tokens.length - 1; i >= 0; i--) {
    final t = tokens[i];
    if (t.isMoney) return i;
    final flag = t.kind == TokenKind.word && t.raw.length <= 1;
    if (!flag) return -1;
  }
  return -1;
}

/// Nominal paling kanan di baris (nilai absolut), null kalau tidak ada.
LineToken? lastMoney(String line) {
  final tokens = tokenizeLine(line);
  final i = lastMoneyIndex(tokens);
  return i < 0 ? null : tokens[i];
}

/// true kalau baris hanya berisi angka/qty/Rp (tanpa kata).
bool isNumericOnly(List<LineToken> tokens) =>
    tokens.isNotEmpty &&
    tokens.any((t) => t.isMoney) &&
    tokens.every((t) => t.kind != TokenKind.word || !RegExp('[A-Za-z0-9]').hasMatch(t.raw));
