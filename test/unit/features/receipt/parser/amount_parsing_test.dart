import 'package:dompetku/features/receipt/parser/amount_parsing.dart';
import 'package:dompetku/features/receipt/parser/receipt_keywords.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('harga format Indonesia', () {
    for (final (text, value) in [
      ('12.900', 12900),
      ('12,900', 12900),
      ('Rp12.900', 12900),
      ('Rp 12.900', 12900),
      ('Rp. 12.900', 12900),
      ('12.900,00', 12900),
      ('12,900.00', 12900),
      ('1.250.000', 1250000),
      ('12.900,-', 12900),
      ('-2.000', 2000),
      ('(2.000)', 2000),
    ]) {
      test(text, () {
        final t = lastMoney('Barang $text');
        expect(t?.value, value);
        expect(t!.formatted, isTrue);
        expect(t.negative, text.contains('-2') || text.startsWith('('));
      });
    }

    test('bukan uang: satuan, persen, jam, tanggal', () {
      expect(lastMoney('Sabun 450ml'), isNull);
      expect(lastMoney('Pajak 10%'), isNull);
      expect(lastMoney('Jam 14:02'), isNull);
      expect(lastMoney('18/12/2026'), isNull);
    });

    test('angka polos tidak dianggap berformat; O dibaca 0 ditandai', () {
      expect(lastMoney('Nasi 15000')!.formatted, isFalse);
      final o = lastMoney('Mie 3.5OO')!;
      expect(o.value, 3500);
      expect(o.ocrFixed, isTrue);
    });
  });

  group('token qty', () {
    List<String> kinds(String s) => [for (final t in tokenizeLine(s)) t.kind.name];

    test('"2 x 6.500", "2x6.500", "2X", "x2", "2 @ 6.500"', () {
      expect(kinds('2 x 6.500'), ['money', 'qtyMark', 'money']);
      expect(kinds('2x6.500'), ['money', 'qtyMark', 'money']);
      expect(kinds('2×6.500'), ['money', 'qtyMark', 'money']);
      expect(tokenizeLine('Es teh 2X').last.value, 2);
      expect(tokenizeLine('Es teh x2').last.value, 2);
      expect(kinds('2 @6.500'), ['money', 'qtyMark', 'money']);
    });
  });

  group('kata kunci', () {
    test('tanggal & jam', () {
      expect(dateIn('TGL 18/12/2026'), DateTime(2026, 12, 18));
      expect(dateIn('18-12-26'), DateTime(2026, 12, 18));
      expect(dateIn('2026-12-18 14:02'), DateTime(2026, 12, 18));
      expect(dateIn('18 DES 2026'), DateTime(2026, 12, 18));
      expect(dateIn('31/02/2026'), isNull);
      expect(dateIn('NPWP 01.337.994.6-092.000'), isNull);
      expect(dateIn('12.900'), isNull);
      expect(timeIn('18/12/2026 14:02:33'), (hour: 14, minute: 2));
      expect(timeIn('Total 12.900'), isNull);
    });

    test('metode bayar dinormalisasi', () {
      expect(paymentIn('DEBIT BCA')?.method, 'BCA');
      expect(paymentIn('QRIS SHOPEE PAY')?.method, 'SHOPEEPAY');
      expect(paymentIn('GO-PAY')?.method, 'GOPAY');
      expect(paymentIn('QRIS')?.method, 'QRIS');
      expect(paymentIn('KARTU DEBIT')?.method, 'DEBIT');
      expect(paymentIn('TUNAI')?.method, 'TUNAI');
      expect(paymentIn('ROTI TAWAR'), isNull);
      expect(isPaymentOnlyLine('KARTU DEBIT BCA'), isTrue);
      expect(isPaymentOnlyLine('ROTI BCA'), isFalse);
    });

    test('total vs subtotal vs ringkasan lain', () {
      expect(totalScore('GRAND TOTAL'), greaterThan(totalScore('TOTAL')));
      expect(totalScore('T0TAL'), greaterThan(0));
      expect(totalScore('TOTAL ITEM 4'), 0);
      expect(totalScore('TUNAI'), 0);
      expect(isSubtotalLine('SUB TOTAL'), isTrue);
      expect(isSubtotalLine('HARGA JUAL :'), isTrue);
      expect(isDiscountLine('DISKON 10%'), isTrue);
      expect(isDiscountLine('PAKET HEMAT AYAM'), isFalse);
      expect(isTaxLine('SERVICE 5%'), isTrue);
      expect(isTaxLine('DPP: 68,909 PPN: 6,891'), isTrue);
    });
  });
}
