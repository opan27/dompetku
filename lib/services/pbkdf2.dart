import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// PBKDF2-HMAC-SHA256 (RFC 8018).
///
/// Fungsi murni & sinkron — panggil lewat `compute` supaya tidak memacetkan
/// UI. [length] dalam byte (default 32 = satu blok SHA-256).
///
/// Kenapa tidak cukup `Hmac(sha256, key).convert()` di setiap iterasi?
/// Versi itu meng-hash ulang blok kunci ipad/opad setiap kali (4 kompresi
/// SHA-256 + alokasi per iterasi) → ±1,2 dtk untuk 100k iterasi di PC, jauh
/// lebih lama di HP. Di sini U1 tetap dihitung dengan `crypto`, lalu iterasi
/// 2..c memakai "midstate" ipad/opad yang dihitung sekali sehingga cukup
/// 2 kompresi per iterasi tanpa alokasi. Hasilnya diuji sama persis dengan
/// `Hmac` dari package `crypto` dan vektor uji RFC 7914 (lihat test).
Uint8List pbkdf2HmacSha256({
  required List<int> password,
  required List<int> salt,
  required int iterations,
  int length = 32,
}) {
  if (iterations < 1) throw ArgumentError.value(iterations, 'iterations');
  if (length < 1) throw ArgumentError.value(length, 'length');

  final hmac = Hmac(sha256, password);

  // Kunci HMAC dipadatkan ke 64 byte (di-hash dulu kalau lebih panjang).
  final key = Uint8List(64)
    ..setAll(0, password.length > 64 ? sha256.convert(password).bytes : password);
  final ipad = _midstate(key, 0x36);
  final opad = _midstate(key, 0x5c);

  const hLen = 32;
  final blocks = (length + hLen - 1) ~/ hLen;
  final out = Uint8List(blocks * hLen);

  final w = Uint32List(64);
  final state = Uint32List(8);
  final u = Uint32List(8);
  final t = Uint32List(8);

  for (var i = 1; i <= blocks; i++) {
    // U1 = HMAC(P, S || INT_32_BE(i))
    final first = Uint8List(salt.length + 4)
      ..setAll(0, salt)
      ..[salt.length] = (i >> 24) & 0xff
      ..[salt.length + 1] = (i >> 16) & 0xff
      ..[salt.length + 2] = (i >> 8) & 0xff
      ..[salt.length + 3] = i & 0xff;
    final u1 = hmac.convert(first).bytes;
    for (var j = 0; j < 8; j++) {
      u[j] = (u1[j * 4] << 24) |
          (u1[j * 4 + 1] << 16) |
          (u1[j * 4 + 2] << 8) |
          u1[j * 4 + 3];
      t[j] = u[j];
    }

    // U2..Uc: HMAC atas pesan 32 byte = satu blok (64 + 32 byte → 768 bit).
    for (var c = 1; c < iterations; c++) {
      _compressDigestBlock(ipad, u, state, w);
      u.setAll(0, state);
      _compressDigestBlock(opad, u, state, w);
      for (var j = 0; j < 8; j++) {
        u[j] = state[j];
        t[j] ^= state[j];
      }
    }

    final off = (i - 1) * hLen;
    for (var j = 0; j < 8; j++) {
      out[off + j * 4] = (t[j] >> 24) & 0xff;
      out[off + j * 4 + 1] = (t[j] >> 16) & 0xff;
      out[off + j * 4 + 2] = (t[j] >> 8) & 0xff;
      out[off + j * 4 + 3] = t[j] & 0xff;
    }
  }
  return length == out.length ? out : Uint8List.sublistView(out, 0, length);
}

/// Bandingkan dua deret byte dalam waktu konstan (tidak berhenti di byte
/// pertama yang beda) supaya tidak bocor lewat timing.
bool constantTimeEquals(List<int> a, List<int> b) {
  var diff = a.length ^ b.length;
  final n = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

// ─── SHA-256 internal (hanya kompresi, untuk midstate HMAC) ─────────────

const _mask = 0xffffffff;

const _iv = <int>[
  0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, //
  0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
];

final _k = Uint32List.fromList(const [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, //
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]);

/// State SHA-256 setelah memproses satu blok `key XOR pad`.
Uint32List _midstate(Uint8List key, int pad) {
  final w = Uint32List(64);
  for (var j = 0; j < 16; j++) {
    w[j] = ((key[j * 4] ^ pad) << 24) |
        ((key[j * 4 + 1] ^ pad) << 16) |
        ((key[j * 4 + 2] ^ pad) << 8) |
        (key[j * 4 + 3] ^ pad);
  }
  final state = Uint32List.fromList(_iv);
  _compress(state, w);
  return state;
}

/// `out = SHA256-lanjutan(mid, digest32 || padding)` untuk pesan total
/// 96 byte (blok kunci 64 + digest 32).
void _compressDigestBlock(
    Uint32List mid, Uint32List digest, Uint32List out, Uint32List w) {
  for (var j = 0; j < 8; j++) {
    w[j] = digest[j];
  }
  w[8] = 0x80000000;
  for (var j = 9; j < 15; j++) {
    w[j] = 0;
  }
  w[15] = 768; // panjang pesan dalam bit: (64 + 32) * 8
  out.setAll(0, mid);
  _compress(out, w);
}

@pragma('vm:prefer-inline')
int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & _mask;

/// Satu kompresi SHA-256; [w] berisi 16 word pertama, diisi sampai 64.
void _compress(Uint32List h, Uint32List w) {
  final k = _k;
  for (var j = 16; j < 64; j++) {
    final x = w[j - 15];
    final y = w[j - 2];
    final s0 = _rotr(x, 7) ^ _rotr(x, 18) ^ (x >> 3);
    final s1 = _rotr(y, 17) ^ _rotr(y, 19) ^ (y >> 10);
    w[j] = (w[j - 16] + s0 + w[j - 7] + s1) & _mask;
  }
  var a = h[0], b = h[1], c = h[2], d = h[3];
  var e = h[4], f = h[5], g = h[6], hh = h[7];
  for (var j = 0; j < 64; j++) {
    final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
    final ch = (e & f) ^ (~e & _mask & g);
    final t1 = (hh + s1 + ch + k[j] + w[j]) & _mask;
    final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
    final maj = (a & b) ^ (a & c) ^ (b & c);
    final t2 = (s0 + maj) & _mask;
    hh = g;
    g = f;
    f = e;
    e = (d + t1) & _mask;
    d = c;
    c = b;
    b = a;
    a = (t1 + t2) & _mask;
  }
  h[0] = (h[0] + a) & _mask;
  h[1] = (h[1] + b) & _mask;
  h[2] = (h[2] + c) & _mask;
  h[3] = (h[3] + d) & _mask;
  h[4] = (h[4] + e) & _mask;
  h[5] = (h[5] + f) & _mask;
  h[6] = (h[6] + g) & _mask;
  h[7] = (h[7] + hh) & _mask;
}
