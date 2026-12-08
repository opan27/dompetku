import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dompetku/services/pbkdf2.dart';
import 'package:flutter_test/flutter_test.dart';

String hex(List<int> v) =>
    v.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// Referensi lambat: PBKDF2 langsung dengan Hmac dari package crypto.
Uint8List reference(List<int> p, List<int> s, int c, int dkLen) {
  final h = Hmac(sha256, p);
  final out = <int>[];
  for (var i = 1; out.length < dkLen; i++) {
    var u = h.convert([...s, i >> 24 & 255, i >> 16 & 255, i >> 8 & 255, i & 255]).bytes;
    final t = Uint8List.fromList(u);
    for (var k = 1; k < c; k++) {
      u = h.convert(u).bytes;
      for (var j = 0; j < 32; j++) {
        t[j] ^= u[j];
      }
    }
    out.addAll(t);
  }
  return Uint8List.fromList(out.sublist(0, dkLen));
}

void main() {
  test('vektor uji RFC 7914 §11 (c=1, dkLen 64)', () {
    final dk = pbkdf2HmacSha256(
        password: utf8.encode('passwd'),
        salt: utf8.encode('salt'),
        iterations: 1,
        length: 64);
    expect(
        hex(dk),
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
        '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783');
  });

  test('vektor uji RFC 7914 §11 (c=80000, dkLen 64)', () {
    final dk = pbkdf2HmacSha256(
        password: utf8.encode('Password'),
        salt: utf8.encode('NaCl'),
        iterations: 80000,
        length: 64);
    expect(
        hex(dk),
        '4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56'
        'a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d');
  });

  test('sama dengan referensi Hmac crypto untuk input acak', () {
    final rnd = Random(42);
    List<int> bytes(int n) => List.generate(n, (_) => rnd.nextInt(256));
    for (final (pLen, sLen, c, dk) in [
      (6, 16, 2, 32),
      (6, 16, 1000, 32),
      (0, 0, 3, 20),
      (64, 16, 7, 40),
      (100, 33, 5, 32), // kunci > 64 byte di-hash dulu
    ]) {
      final p = bytes(pLen);
      final s = bytes(sLen);
      expect(
          pbkdf2HmacSha256(password: p, salt: s, iterations: c, length: dk),
          reference(p, s, c, dk),
          reason: 'p=$pLen s=$sLen c=$c dk=$dk');
    }
  });

  test('argumen tidak valid ditolak', () {
    expect(() => pbkdf2HmacSha256(password: [1], salt: [1], iterations: 0),
        throwsArgumentError);
  });

  test('constantTimeEquals', () {
    expect(constantTimeEquals([1, 2, 3], [1, 2, 3]), isTrue);
    expect(constantTimeEquals([1, 2, 3], [1, 2, 4]), isFalse);
    expect(constantTimeEquals([1, 2, 3], [1, 2]), isFalse);
    expect(constantTimeEquals([], []), isTrue);
  });
}
