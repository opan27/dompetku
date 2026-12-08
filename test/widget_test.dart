import 'package:flutter_test/flutter_test.dart';

import 'package:dompetku/main.dart';

void main() {
  test('DompetkuApp bisa dibuat', () {
    // Smoke test sederhana; widget test layar ada di test/widget/.
    expect(const DompetkuApp(), isA<DompetkuApp>());
  });
}
