import 'package:dompetku/core/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('rupiah()', () {
    test('nol tanpa tanda, juga saat sign: true', () {
      expect(rupiah(0), 'Rp 0');
      expect(rupiah(0, sign: true), 'Rp 0');
    });

    test('positif', () {
      expect(rupiah(5), 'Rp 5');
      expect(rupiah(1000), 'Rp 1.000');
      expect(rupiah(4250000), 'Rp 4.250.000');
      expect(rupiah(4250000, sign: true), '+Rp 4.250.000');
    });

    test('negatif selalu bertanda minus', () {
      expect(rupiah(-25000), '−Rp 25.000');
      expect(rupiah(-25000, sign: true), '−Rp 25.000');
      expect(rupiah(-1, sign: true), '−Rp 1');
    });

    test('angka besar 11 digit', () {
      expect(rupiah(12345678901), 'Rp 12.345.678.901');
      expect(rupiah(99999999999, sign: true), '+Rp 99.999.999.999');
      expect(rupiah(-10000000000), '−Rp 10.000.000.000');
    });
  });

  group('ribuan (kertas struk, tanpa Rp)', () {
    test('titik ribuan, tanda minus/plus', () {
      expect(ribuan(0), '0');
      expect(ribuan(10500), '10.500');
      expect(ribuan(-2000), '−2.000');
      expect(ribuan(9743, sign: true), '+9.743');
      expect(ribuan(0, sign: true), '0');
    });
  });
}
