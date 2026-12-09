import 'dart:convert';
import 'dart:typed_data';

import 'package:dompetku/services/backup_cipher.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _hex(String s) =>
    Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);

String _toHex(List<int> b) => b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();

void main() {
  // Cipher nyata (bukan fake). Varian isolate & langsung sama-sama dites.
  for (final useIsolate in [false, true]) {
    group('AesGcmBackupCipher (isolate: $useIsolate)', () {
      final cipher = AesGcmBackupCipher(useIsolate: useIsolate);
      final key = deriveBackupKey(BackupKdfRequest(utf8.encode('rahasia1'), Uint8List(16), 1000));
      final wrongKey = deriveBackupKey(BackupKdfRequest(utf8.encode('rahasia2'), Uint8List(16), 1000));
      final nonce = Uint8List.fromList(List.generate(12, (i) => i + 1));
      final aad = Uint8List.fromList(utf8.encode('DOMPIBAK header'));
      final plain = Uint8List.fromList(List.generate(5000, (i) => (i * 31) & 0xff));

      test('metadata', () {
        expect(cipher.isAvailable, isTrue);
        expect(cipher.algorithm, 'aes-256-gcm');
        expect(cipher.nonceLength, 12);
      });

      test('round-trip; keluaran = ciphertext + MAC 16 byte', () async {
        final ct = await cipher.encrypt(key: key, nonce: nonce, plaintext: plain, aad: aad);
        expect(ct.length, plain.length + 16);
        expect(ct.sublist(0, 64), isNot(plain.sublist(0, 64)));
        final back = await cipher.decrypt(key: key, nonce: nonce, ciphertext: ct, aad: aad);
        expect(back, plain);
      });

      test('password (kunci) salah ditolak', () async {
        final ct = await cipher.encrypt(key: key, nonce: nonce, plaintext: plain, aad: aad);
        await expectLater(cipher.decrypt(key: wrongKey, nonce: nonce, ciphertext: ct, aad: aad),
            throwsA(isA<BackupCipherAuthException>()));
      });

      test('ciphertext dirusak ditolak', () async {
        final ct = await cipher.encrypt(key: key, nonce: nonce, plaintext: plain, aad: aad);
        ct[100] ^= 0x01;
        await expectLater(cipher.decrypt(key: key, nonce: nonce, ciphertext: ct, aad: aad),
            throwsA(isA<BackupCipherAuthException>()));
      });

      test('MAC dirusak ditolak', () async {
        final ct = await cipher.encrypt(key: key, nonce: nonce, plaintext: plain, aad: aad);
        ct[ct.length - 1] ^= 0x80;
        await expectLater(cipher.decrypt(key: key, nonce: nonce, ciphertext: ct, aad: aad),
            throwsA(isA<BackupCipherAuthException>()));
      });

      test('header (AAD) / nonce diubah ditolak', () async {
        final ct = await cipher.encrypt(key: key, nonce: nonce, plaintext: plain, aad: aad);
        final otherAad = Uint8List.fromList(aad)..[0] ^= 0x01;
        await expectLater(cipher.decrypt(key: key, nonce: nonce, ciphertext: ct, aad: otherAad),
            throwsA(isA<BackupCipherAuthException>()));
        final otherNonce = Uint8List.fromList(nonce)..[11] ^= 0x01;
        await expectLater(cipher.decrypt(key: key, nonce: otherNonce, ciphertext: ct, aad: aad),
            throwsA(isA<BackupCipherAuthException>()));
      });

      test('ciphertext lebih pendek dari MAC ditolak', () async {
        await expectLater(cipher.decrypt(key: key, nonce: nonce, ciphertext: Uint8List(10), aad: aad),
            throwsA(isA<BackupCipherAuthException>()));
      });
    });
  }

  test('vektor uji AES-256-GCM (GCM spec, test case 16)', () async {
    const cipher = AesGcmBackupCipher(useIsolate: false);
    final key = _hex('feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308');
    final nonce = _hex('cafebabefacedbaddecaf888');
    final aad = _hex('feedfacedeadbeeffeedfacedeadbeefabaddad2');
    final plain = _hex('d9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a72'
        '1c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39');
    final out = await cipher.encrypt(key: key, nonce: nonce, plaintext: plain, aad: aad);
    expect(
      _toHex(out),
      '522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa'
      '8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662'
      '76fc6ece0f4e1768cddf8853bb2d551b',
    );
  });

  test('panjang kunci / nonce salah → ArgumentError', () {
    const cipher = AesGcmBackupCipher(useIsolate: false);
    expect(
        () => cipher.encrypt(key: Uint8List(16), nonce: Uint8List(12), plaintext: Uint8List(1), aad: Uint8List(0)),
        throwsArgumentError);
    expect(
        () => cipher.encrypt(key: Uint8List(32), nonce: Uint8List(16), plaintext: Uint8List(1), aad: Uint8List(0)),
        throwsArgumentError);
  });
}
