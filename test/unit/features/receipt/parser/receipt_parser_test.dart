import 'package:dompetku/features/receipt/parser/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import 'receipt_fixtures.dart';

/// Ringkas item jadi "nama|qty|satuan|diskon|total".
List<String> _items(ParsedReceipt r) =>
    [for (final i in r.items) '${i.name}|${i.qty}|${i.unitPrice}|${i.discount}|${i.lineTotal}'];

void main() {
  test('contoh desain: item, qty, subtotal, diskon, total, BCA, tanggal+jam', () {
    final r = parseReceiptLines(designReceipt);
    expect(r.merchant, 'TOKO SERBA ADA');
    expect(_items(r), [
      'Mi goreng|3|3500|0|10500',
      'Roti tawar|1|16900|0|16900',
      'Teh botol|2|5000|0|10000',
      'Sabun cair 450ml|1|24500|0|24500',
      'Tisu wajah|1|15900|0|15900',
    ]);
    expect(r.items.where((i) => i.lowConfidence), isEmpty);
    expect(r.itemsTotal, 77800);
    expect(r.subtotal, 77800);
    expect(r.discount, 2000);
    expect(r.tax, 0);
    expect(r.taxIncluded, isFalse);
    expect(r.total, 75800);
    expect(r.paymentMethod, 'BCA');
    expect(r.purchasedAt, DateTime(2026, 12, 18, 14, 2));
    expect(r.hasTime, isTrue);
    expect(r.rawText, designReceipt);
  });

  test('minimarket A: kolom qty/harga/total, PPN footer = sudah termasuk, TUNAI', () {
    final r = parseReceiptLines(minimarketA);
    expect(r.merchant, 'Indomaret');
    expect(_items(r), [
      'AQUA 600ML|2|3500|0|7000',
      'INDOMIE GRG|3|3100|0|9300',
      'CHITATO 68G|1|9200|0|9200',
    ]);
    expect(r.subtotal, 25500);
    expect(r.total, 25500);
    expect(r.taxIncluded, isTrue);
    expect(r.tax, 0);
    expect(r.discount, 0);
    expect(r.paymentMethod, 'TUNAI');
    expect(r.purchasedAt, DateTime(2026, 12, 18, 9, 41));
  });

  test('minimarket B: nama & qty beda baris, diskon item, footer hemat diabaikan', () {
    final r = parseReceiptLines(minimarketB);
    expect(r.merchant, 'Alfamart');
    expect(_items(r), [
      'ROTI TAWAR SARI|1|15900|0|15900',
      'SUSU UHT 1L|2|19000|4000|34000',
      'SABUN LIFEBUOY|1|8500|0|8500',
    ]);
    expect(r.itemsTotal, 58400);
    expect(r.discount, 0, reason: 'diskon item tidak dihitung lagi di tingkat struk');
    expect(r.total, 58400);
    expect(r.subtotal, isNull);
    expect(r.paymentMethod, 'TUNAI');
    expect(r.purchasedAt, DateTime(2026, 12, 18, 19, 5));
  });

  test('resto: Rp, qty x3 & 2 @, service + PB1 dijumlah jadi pajak, QRIS', () {
    final r = parseReceiptLines(restoTax);
    expect(r.merchant, 'RM SEDERHANA BINTARO');
    expect(_items(r), [
      'Nasi Putih|3|7000|0|21000',
      'Rendang Daging|1|32000|0|32000',
      'Ayam Pop|2|16000|0|32000',
      'Es Teh Manis|3|6000|0|18000',
    ]);
    expect(r.subtotal, 103000);
    expect(r.tax, 5150 + 10815);
    expect(r.taxIncluded, isFalse);
    expect(r.total, 118965);
    expect(r.subtotal! - r.discount + r.tax, r.total);
    expect(r.paymentMethod, 'QRIS');
    expect(r.purchasedAt, DateTime(2026, 12, 18, 12, 35));
  });

  test('diskon per item dikurangkan dari item sebelumnya; DEBIT BCA → BCA', () {
    final r = parseReceiptLines(itemDiscount);
    expect(_items(r), [
      'Apel Fuji 1kg|1|45000|4500|40500',
      'Jeruk Medan|1|30000|0|30000',
      'Pisang Cavendish|1|22000|2000|20000',
    ]);
    expect(r.discount, 0);
    expect(r.itemsTotal, 90500);
    expect(r.subtotal, 90500);
    expect(r.total, 90500);
    expect(r.paymentMethod, 'BCA');
    expect(r.purchasedAt, DateTime(2026, 12, 17, 8, 15));
  });

  test('format qty: "2x" di depan, "2X" di belakang, "3 x 18.000", "@ 8.000"', () {
    final r = parseReceiptLines(qtyReceipt);
    expect(r.merchant, 'KOPI KENANGAN');
    expect(_items(r), [
      'Kopi Kenangan Mantan|2|19000|0|38000',
      'Es Coklat|2|22000|0|44000',
      'Croissant|3|18000|0|54000',
      'Air Mineral|1|8000|0|8000',
    ]);
    expect(r.total, 144000);
    expect(r.paymentMethod, 'GOPAY');
  });

  test('struk blur: hasil parsial tanpa crash, item meragukan ditandai rendah', () {
    final r = parseReceiptLines(blurry);
    expect(r.merchant, 'T0K0 MAKMUR');
    expect(r.total, 19000, reason: '"T0TAL" tetap dikenali');
    expect(r.purchasedAt, isNull, reason: 'tanggal rusak tidak ditebak');
    final byName = {for (final i in r.items) i.name: i};
    expect(byName['Mie instan']?.lineTotal, 3500, reason: 'O dibaca 0');
    expect(byName['Mie instan']!.lowConfidence, isTrue);
    expect(byName['Ro']!.lowConfidence, isTrue, reason: 'nama < 3 huruf');
    expect(byName['Kpi susu']!.lowConfidence, isTrue, reason: 'harga tidak wajar');
    expect(byName['G@#\$ %%']!.lowConfidence, isTrue);
  });

  test('pajak sudah termasuk: subtotal − diskon == TOTAL → taxIncluded, tax 0', () {
    final r = parseReceiptLines(taxIncludedReceipt);
    expect(_items(r), ['Latte|2|25000|0|50000', 'Pasta|1|50000|0|50000']);
    expect(r.taxIncluded, isTrue);
    expect(r.tax, 0);
    expect(r.total, 100000);
    expect(r.paymentMethod, 'OVO');
    expect(r.purchasedAt, DateTime(2026, 12, 18, 20, 10));
  });

  test('fixture lama warung kopi: item ber-Rp & ,00, pajak tidak termasuk', () {
    const text = '''
KEDAI KOPI SENJA
Jl. Kaliurang Km 5, Yogyakarta
Telp 0812-3456-7890
10/12/2026 16:05
Es Kopi Susu x2      Rp 36.000
Roti Bakar           Rp 18.000,00
Subtotal             Rp 54.000,00
Pajak 10%            Rp 5.400,00
Grand Total          Rp 59.400,00
Bayar                Rp 100.000,00
Kembali              Rp 40.600,00
''';
    final r = parseReceiptLines(text);
    expect(_items(r), ['Es Kopi Susu|2|18000|0|36000', 'Roti Bakar|1|18000|0|18000']);
    expect(r.subtotal, 54000);
    expect(r.tax, 5400);
    expect(r.total, 59400);
    expect(r.paymentMethod, isNull);
  });

  test('"Paket Hemat" tetap item, bukan diskon; harga tanpa pemisah tetap terbaca', () {
    final r = parseReceiptLines('WARUNG BU SRI\nPaket Hemat Ayam  25.000\nNasi rames 15000\nTOTAL 40.000');
    expect(_items(r), ['Paket Hemat Ayam|1|25000|0|25000', 'Nasi rames|1|15000|0|15000']);
    expect(r.items[1].lowConfidence, isFalse);
    expect(r.discount, 0);
  });

  test('nama bank di nama item tidak dianggap metode bayar', () {
    final r = parseReceiptLines('WARUNG MAKAN\nAyam Jago Bakar 25.000\nEs Teh Mega\n1 x 10.000 10.000\nTOTAL 35.000\nTUNAI 50.000');
    expect(r.items.map((i) => i.name), ['Ayam Jago Bakar', 'Es Teh Mega']);
    expect(r.paymentMethod, 'TUNAI');
  });

  test('label ringkasan & angka beda baris', () {
    final r = parseReceiptLines('WARUNG BU SRI\nNasi rames 15.000\nTOTAL\n15.000\nTUNAI\n20.000');
    expect(r.total, 15000);
    expect(r.items.single.lineTotal, 15000);
    expect(r.paymentMethod, 'TUNAI');
  });

  test('tidak pernah crash: kosong, sampah, angka saja', () {
    for (final t in ['', '\n\n', '!!!***???', '12345\n67890', 'Terima kasih', 'x x x @ @ Rp Rp', '-\n(\n)']) {
      final r = parseReceiptLines(t);
      expect(r.items, isEmpty, reason: t);
      expect(r.total, isNull, reason: t);
    }
    expect(parseReceipt(const []).items, isEmpty);
  });

  test('item dengan confidence OCR rendah → lowConfidence', () {
    final r = parseReceiptRows(const [
      ReceiptRow('TOKO ABC'),
      ReceiptRow('Roti tawar  16.900', confidence: 0.95),
      ReceiptRow('Susu kotak  6.500', confidence: 0.55),
    ]);
    expect(r.items[0].lowConfidence, isFalse);
    expect(r.items[1].lowConfidence, isTrue);
    expect(r.items[1].confidence, 0.55);
  });

  group('OCR berposisi', () {
    OcrElement el(String t, double left, double top, {double w = 150, double h = 20, double? conf}) =>
        OcrElement(t, left: left, top: top, right: left + w, bottom: top + h, confidence: conf);

    test('kolom kiri & kanan beda blok dengan Y sedikit beda → satu baris', () {
      final rows = groupOcrRows([
        // Blok nama (kiri)
        el('Roti tawar', 10, 100),
        el('Teh botol 2x5.000', 10, 128),
        el('TOTAL', 10, 156),
        // Blok harga (kanan), foto agak miring
        el('16.900', 300, 106, w: 80),
        el('10.000', 300, 133, w: 80),
        el('26.900', 300, 162, w: 80),
        el('TOKO ABC', 60, 20),
      ]);
      expect(rows.map((r) => r.text), ['TOKO ABC', 'Roti tawar  16.900', 'Teh botol 2x5.000  10.000', 'TOTAL  26.900']);
    });

    test('baris sekolom yang berdekatan tidak digabung', () {
      final rows = groupOcrRows([el('Baris satu', 10, 100), el('Baris dua', 20, 112)]);
      expect(rows.length, 2);
    });

    test('parseReceipt: item, total & confidence dari ML Kit', () {
      final r = parseReceipt([
        el('TOKO ABC', 60, 20),
        el('18/12/2026 14:02', 60, 50),
        el('Roti tawar', 10, 100, conf: 0.97),
        el('Sabun cair', 10, 130, conf: 0.62),
        el('Subtotal', 10, 160),
        el('TOTAL', 10, 190),
        el('16.900', 300, 104, w: 80, conf: 0.99),
        el('24.500', 300, 133, w: 80, conf: 0.9),
        el('41.400', 300, 163, w: 80),
        el('41.400', 300, 192, w: 80),
      ]);
      expect(r.merchant, 'TOKO ABC');
      expect(_items(r), ['Roti tawar|1|16900|0|16900', 'Sabun cair|1|24500|0|24500']);
      expect(r.items[0].lowConfidence, isFalse);
      expect(r.items[1].lowConfidence, isTrue);
      expect(r.subtotal, 41400);
      expect(r.total, 41400);
      expect(r.purchasedAt, DateTime(2026, 12, 18, 14, 2));
      expect(r.rawText, contains('Roti tawar  16.900'));
    });
  });
}
