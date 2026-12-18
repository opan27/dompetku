// Parser struk pintar (T-45 §1): item, subtotal, diskon, pajak, total, toko,
// tanggal, metode bayar. Fungsi murni; tidak pernah melempar — kalau ada
// yang gagal, hasil parsial dikembalikan.
import '../../../services/ocr/receipt_parser.dart' show receiptBrands;
import 'amount_parsing.dart';
import 'line_grouping.dart';
import 'receipt_keywords.dart';
import 'receipt_models.dart';

export 'line_grouping.dart' show ReceiptRow, groupOcrRows;
export 'receipt_models.dart';

/// Parse dari hasil OCR berposisi (TextLine ML Kit).
ParsedReceipt parseReceipt(List<OcrElement> elements) {
  List<ReceiptRow> rows;
  try {
    rows = groupOcrRows(elements);
  } catch (_) {
    rows = [for (final e in elements) ReceiptRow(e.text.trim(), confidence: e.confidence)];
  }
  return parseReceiptRows(rows);
}

/// Parse dari teks polos; tiap baris teks = satu baris struk.
ParsedReceipt parseReceiptLines(String text) => parseReceiptRows(rowsFromText(text), rawText: text);

/// Parse dari baris yang sudah dikelompokkan.
ParsedReceipt parseReceiptRows(List<ReceiptRow> rows, {String? rawText}) {
  final raw = rawText ?? rows.map((r) => r.text).join('\n');
  final p = _Parser(rows);
  try {
    p.run();
  } catch (_) {
    // Hasil parsial: apa pun yang sudah terkumpul tetap dipakai.
  }
  try {
    return p.build(raw);
  } catch (_) {
    return ParsedReceipt(rawText: raw);
  }
}

class _Item {
  _Item(this.name, this.qty, this.unitPrice, this.gross, this.confidence);
  final String name;
  final int qty;
  final int unitPrice;

  /// Total baris tercetak sebelum diskon item.
  final int gross;
  int discount = 0;
  double confidence;
}

enum _Summary { subtotal, discount, tax, total }

class _Parser {
  _Parser(List<ReceiptRow> rows)
      : rows = [
          for (final r in rows)
            if (_isUseful(r.text)) ReceiptRow(r.text.replaceAll(RegExp(r'\s+'), ' ').trim(), confidence: r.confidence),
        ];

  final List<ReceiptRow> rows;

  String? merchant;
  int merchantIndex = -1;
  DateTime? date;
  ({int hour, int minute})? time;
  String? payment;
  final items = <_Item>[];
  final itemRows = <int>{};
  int? subtotal;
  final receiptDiscounts = <int>[];
  int tax = 0;
  int taxAfterTotal = 0;
  bool taxIncludedHint = false;
  int? total;
  int totalScoreBest = 0;

  /// Baris sampah: kurang dari 2 huruf/angka.
  static bool _isUseful(String s) => RegExp('[A-Za-z0-9]').allMatches(s).length >= 2;

  void run() {
    _guard(_findMerchant);
    _guard(_findDateTime);
    _guard(_parseBody);
    _guard(_findPayment);
  }

  void _guard(void Function() step) {
    try {
      step();
    } catch (_) {}
  }

  // ─── Toko ──────────────────────────────────────────────────────────────

  void _findMerchant() {
    for (var i = 0; i < rows.length && i < 8; i++) {
      final up = rows[i].text.toUpperCase();
      for (final e in receiptBrands.entries) {
        if (up.contains(e.key)) {
          merchant = e.value;
          merchantIndex = i;
          return;
        }
      }
    }
    for (var i = 0; i < rows.length && i < 3; i++) {
      final text = rows[i].text;
      final up = text.toUpperCase();
      final letters = RegExp('[A-Za-z]').allMatches(text).length;
      final nonSpace = text.replaceAll(RegExp(r'\s'), '').length;
      if (letters < 3 || letters * 2 < nonSpace) continue;
      if (isIgnoredLine(up, text) || dateIn(up) != null || timeIn(text) != null) continue;
      if (totalScore(up) > 0 || isSubtotalLine(up) || isPaidLine(up)) continue;
      if (RegExp(r'\b(SELAMAT|WELCOME|RECEIPT)\b').hasMatch(up)) continue;
      if (tokenizeLine(text).any((t) => t.isMoney && t.formatted)) continue;
      final clean = text.replaceAll(RegExp(r'^[\s\-=*#:.,]+|[\s\-=*#:,]+$'), '');
      if (clean.length >= 3) {
        merchant = clean;
        merchantIndex = i;
        return;
      }
    }
  }

  // ─── Tanggal, jam, metode bayar ───────────────────────────────────────

  void _findDateTime() {
    for (final r in rows) {
      final d = dateIn(r.text.toUpperCase());
      if (d != null) {
        date = d;
        time = timeIn(r.text);
        break;
      }
    }
    if (time == null) {
      for (final r in rows) {
        final t = timeIn(r.text);
        if (t != null) {
          time = t;
          break;
        }
      }
    }
  }

  void _findPayment() {
    var best = 0;
    for (var i = 0; i < rows.length; i++) {
      // Baris toko & item dilewati: "Ayam Jago" bukan bank Jago.
      if (i == merchantIndex || itemRows.contains(i)) continue;
      final up = rows[i].text.toUpperCase();
      if (isAddressLine(up)) continue;
      final p = paymentIn(up);
      if (p != null && p.priority > best) {
        best = p.priority;
        payment = p.method;
      }
    }
  }

  // ─── Badan struk ──────────────────────────────────────────────────────

  bool seenSubtotal = false;
  bool seenTotal = false;
  bool lastWasItem = false;
  ReceiptRow? pendingName;
  _Summary? pendingSummary;
  int pendingTotalScore = 0;

  void _parseBody() {
    for (var i = 0; i < rows.length; i++) {
      try {
        _row(i, rows[i]);
      } catch (_) {
        lastWasItem = false;
      }
    }
  }

  void _row(int index, ReceiptRow row) {
    final text = row.text;
    final up = text.toUpperCase();
    final tokens = tokenizeLine(text);
    final mi = lastMoneyIndex(tokens);
    final money = mi < 0 ? null : tokens[mi];

    // Label ringkasan di satu baris, angkanya di baris berikutnya.
    final pending = pendingSummary;
    pendingSummary = null;
    if (pending != null && money != null && isNumericOnly(tokens)) {
      _applySummary(pending, money, pendingTotalScore);
      return;
    }

    if (isPaidLine(up) && totalScore(up) == 0) return _skip();

    final summary = _summaryKind(up, money);
    if (summary != null) {
      if (summary == _Summary.total) {
        seenTotal = true;
        pendingTotalScore = totalScore(up);
      }
      if (summary == _Summary.subtotal) seenSubtotal = true;
      if (summary == _Summary.tax && mentionsTaxIncluded(up)) taxIncludedHint = true;
      if (money != null) {
        _applySummary(summary, money, pendingTotalScore);
      } else {
        pendingSummary = summary;
      }
      pendingName = null;
      if (summary != _Summary.discount) lastWasItem = false;
      return;
    }

    if (index == merchantIndex || isIgnoredLine(up, text) || dateIn(up) != null || isPaymentOnlyLine(up)) {
      return _skip();
    }
    // Setelah TOTAL hanya ada info pembayaran & footer.
    if (seenTotal) return;

    if (money == null) {
      pendingName = RegExp('[A-Za-z]').allMatches(text).length >= 3 ? row : null;
      lastWasItem = false;
      return;
    }
    // Nominal negatif tanpa label diskon = potongan untuk item sebelumnya.
    if (money.negative) {
      _applySummary(_Summary.discount, money, 0);
      return;
    }

    final usePending = isNumericOnly(tokens) && pendingName != null;
    if (isNumericOnly(tokens) && !usePending) return _skip();
    // Baris kepala struk (3 teratas) butuh harga berformat agar jadi item.
    if (index < 3 && items.isEmpty && !money.formatted) return _skip();

    final item = _parseItem(tokens, mi, row.confidence, usePending ? pendingName : null);
    pendingName = null;
    if (item == null) return _skip();
    items.add(item);
    itemRows.add(index);
    if (usePending) itemRows.add(index - 1);
    lastWasItem = true;
  }

  void _skip() {
    lastWasItem = false;
    pendingName = null;
  }

  _Summary? _summaryKind(String up, LineToken? money) {
    if (isSubtotalLine(up)) return _Summary.subtotal;
    if (isDiscountLine(up) || (money != null && money.negative && mentionsDiscount(up))) return _Summary.discount;
    if (isTaxLine(up)) return _Summary.tax;
    if (totalScore(up) > 0) return _Summary.total;
    return null;
  }

  void _applySummary(_Summary kind, LineToken money, int score) {
    final v = money.value!;
    switch (kind) {
      case _Summary.subtotal:
        subtotal ??= v;
      case _Summary.discount:
        if (seenTotal || v <= 0) return; // "Anda hemat" di footer = info saja
        final last = items.isEmpty ? null : items.last;
        if (!seenSubtotal && lastWasItem && last != null && last.gross - last.discount > v) {
          last.discount += v;
        } else {
          receiptDiscounts.add(v);
        }
      case _Summary.tax:
        if (seenTotal) {
          taxAfterTotal += v;
        } else {
          tax += v;
        }
      case _Summary.total:
        if (score > totalScoreBest || (score == totalScoreBest && v > (total ?? 0))) {
          total = v;
          totalScoreBest = score;
        }
    }
  }

  // ─── Item ─────────────────────────────────────────────────────────────

  _Item? _parseItem(List<LineToken> tokens, int mi, double? ocrConf, ReceiptRow? nameRow) {
    final totalTok = tokens[mi];
    final gross = totalTok.value!;
    if (gross <= 0) return null;
    final rem = [for (final t in tokens.sublist(0, mi)) if (t.kind != TokenKind.currency) t];
    var qty = 1;
    int? unit;
    var conf = 1.0;
    var fixed = totalTok.ocrFixed;

    bool isQtyNumber(LineToken t) => t.isMoney && !t.formatted && !t.negative && RegExp(r'^\d{1,3}$').hasMatch(t.raw);

    int n() => rem.length;
    LineToken at(int fromEnd) => rem[rem.length - fromEnd];

    if (n() >= 3 && isQtyNumber(at(3)) && at(2).kind == TokenKind.qtyMark && at(1).isMoney) {
      // "3 x 3.500"
      qty = at(3).value!;
      unit = at(1).value;
      fixed |= at(1).ocrFixed;
      rem.removeRange(n() - 3, n());
    } else if (n() >= 2 && at(2).kind == TokenKind.qtyMark && at(1).isMoney) {
      // "@ 3.500"
      unit = at(1).value;
      fixed |= at(1).ocrFixed;
      if (unit! > 0 && gross % unit == 0) qty = gross ~/ unit;
      rem.removeRange(n() - 2, n());
    } else if (n() >= 2 && isQtyNumber(at(2)) && at(1).kind == TokenKind.qtyMark) {
      // "2 x" (harga satuan tidak tercetak)
      qty = at(2).value!;
      rem.removeRange(n() - 2, n());
    } else if (n() >= 1 && at(1).kind == TokenKind.qty) {
      // "x2" / "2X"
      qty = at(1).value!;
      rem.removeLast();
    } else if (n() >= 2 && at(2).isPlainSmallInt && at(1).isMoney && at(1).formatted &&
        at(2).value! > 0 && at(2).value! * at(1).value! == gross) {
      // Indomaret: "AQUA 600ML  2  3,500  7,000"
      qty = at(2).value!;
      unit = at(1).value;
      rem.removeRange(n() - 2, n());
    } else if (n() >= 2 && at(1).isPlainSmallInt && totalTok.formatted && at(1).value! > 0 && gross % at(1).value! == 0) {
      // Alfamart: "SUSU UHT 1L  2  38.000"
      qty = at(1).value!;
      rem.removeLast();
    }
    // Qty di depan: "2x Es teh" / "2 x Es teh".
    if (qty == 1 && rem.isNotEmpty && rem.first.kind == TokenKind.qty) {
      qty = rem.removeAt(0).value!;
    } else if (qty == 1 && rem.length >= 2 && isQtyNumber(rem[0]) && rem[1].kind == TokenKind.qtyMark) {
      qty = rem[0].value!;
      rem.removeRange(0, 2);
    }
    // Kode barang di depan (PLU/barcode).
    if (rem.isNotEmpty && rem.first.isMoney && !rem.first.formatted && rem.first.raw.length >= 4) rem.removeAt(0);

    var name = nameRow?.text ?? rem.map((t) => t.raw).join(' ');
    name = name.replaceAll(RegExp(r'^[\s\-=*#:.,]+|[\s\-=*#:,]+$'), '').trim();
    final letters = RegExp('[A-Za-z]').allMatches(name).length;
    if (letters == 0) return null;

    if (qty <= 0) qty = 1;
    if (unit == null) {
      unit = gross ~/ qty;
      if (gross % qty != 0) conf = 0.6;
    } else if (unit * qty != gross) {
      conf = 0.6; // angka tercetak tidak cocok satu sama lain
    }
    if (fixed) conf = conf < 0.6 ? conf : 0.6;
    if (!totalTok.formatted) {
      final cap = gross >= 1000 ? 0.85 : 0.7;
      if (cap < conf) conf = cap;
    }
    final nonSpace = name.replaceAll(RegExp(r'\s'), '').length;
    if (letters * 2 < nonSpace && conf > 0.6) conf = 0.6; // nama penuh simbol/angka
    for (final c in [ocrConf, nameRow?.confidence]) {
      if (c != null && c < conf) conf = c;
    }
    return _Item(name, qty, unit, gross, conf);
  }

  // ─── Hasil ────────────────────────────────────────────────────────────

  ParsedReceipt build(String raw) {
    final parsedItems = [
      for (final i in items)
        ParsedItem(
          name: i.name,
          qty: i.qty,
          unitPrice: i.unitPrice,
          discount: i.discount,
          lineTotal: i.gross - i.discount,
          confidence: i.confidence,
        ),
    ];
    // "Total diskon/Anda hemat" yang sama dengan jumlah diskon item = ringkasan,
    // jangan dihitung dua kali.
    final itemDiscounts = items.fold(0, (s, i) => s + i.discount);
    final discounts = [...receiptDiscounts];
    if (itemDiscounts > 0) discounts.remove(itemDiscounts);
    final discount = discounts.fold(0, (s, v) => s + v);

    final itemsTotal = parsedItems.fold(0, (s, i) => s + i.lineTotal);
    final base = subtotal ?? itemsTotal;
    var taxIncluded = taxIncludedHint;
    var outTax = tax;
    final t = total;
    if (t != null && outTax > 0 && base > 0 && base - discount + outTax != t && base - discount == t) {
      taxIncluded = true;
    }
    if (outTax == 0 && taxAfterTotal > 0) taxIncluded = true;
    if (taxIncluded) outTax = 0;

    final d = date;
    final tm = time;
    return ParsedReceipt(
      merchant: merchant,
      purchasedAt: d == null ? null : DateTime(d.year, d.month, d.day, tm?.hour ?? 0, tm?.minute ?? 0),
      hasTime: d != null && tm != null,
      paymentMethod: payment,
      items: parsedItems,
      subtotal: subtotal,
      discount: discount,
      tax: outTax,
      taxIncluded: taxIncluded,
      total: total,
      rawText: raw,
    );
  }
}
