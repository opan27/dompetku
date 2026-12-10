import 'package:dompetku/core/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('rupiahShort(): ringkas rb/jt/M, pembulatan ke atas di batas', () {
    expect(rupiahShort(0), '0');
    expect(rupiahShort(950), '950');
    expect(rupiahShort(1000), '1rb');
    expect(rupiahShort(850000), '850rb');
    expect(rupiahShort(999499), '999rb');
    expect(rupiahShort(999500), '1jt');
    expect(rupiahShort(3120000), '3,1jt');
    expect(rupiahShort(2000000), '2jt');
    expect(rupiahShort(999949999), '999,9jt');
    expect(rupiahShort(999950000), '1M');
    expect(rupiahShort(1250000000), '1,3M');
    expect(rupiahShort(12345678901), '12,3M');
    expect(rupiahShort(-25000), '−25rb');
  });
}
