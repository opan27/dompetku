// parseCaptureText (PRD §7.2): teks salinan / dibagikan → transaksi, memakai
// parser umum notifikasi yang sama (termasuk pengabaian non-transaksi).
import 'package:dompetku/services/capture/text_capture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'capture_fixtures.dart';

void main() {
  group('fixture', () {
    for (final f in captureFixtures) {
      test(f.name, () {
        final r = parseCaptureText(f.text);
        if (!f.isTransaction) {
          expect(r, isNull);
          return;
        }
        expect(r, isNotNull);
        expect(r!.type, f.type);
        expect(r.amount, f.amount);
        if (f.counterparty != null) expect(r.counterparty, f.counterparty);
        expect(r.text, f.text.trim());
      });
    }
  });

  test('teks kosong / spasi → null', () {
    expect(parseCaptureText(''), isNull);
    expect(parseCaptureText('   \n '), isNull);
  });

  test('teks kepanjangan bukan pesan transaksi', () {
    final long = 'Pembayaran Rp10.000 berhasil. ${'bla ' * 600}';
    expect(long.length, greaterThan(maxCaptureTextLength));
    expect(parseCaptureText(long), isNull);
  });

  test('spasi tepi dirapikan di text', () {
    expect(parseCaptureText('  Transfer Rp50.000 ke Budi berhasil \n')!.text, 'Transfer Rp50.000 ke Budi berhasil');
  });

  test('nominal 0 ditolak', () {
    expect(parseCaptureText('Transfer Rp0 ke Budi berhasil'), isNull);
  });
}
