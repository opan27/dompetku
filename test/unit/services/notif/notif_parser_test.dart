import 'package:dompetku/services/notif/notif_parser.dart';
import 'package:dompetku/services/notif/parsers/bca_parser.dart';
import 'package:dompetku/services/notif/parsers/generic_parser.dart';
import 'package:dompetku/services/notif/parsers/seabank_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

RawNotif raw(String title, String body, {String pkg = 'com.contoh.app'}) =>
    RawNotif(packageName: pkg, title: title, body: body, postedAt: DateTime(2026, 12, 10, 9));

void main() {
  group('fixture wajib PRD §7.1', () {
    test('myBCA Catatan Finansial', () {
      expect(
        parseNotification(raw('Catatan Finansial', 'Pemasukan sebesar IDR 100,000.00 dari A****** P****.', pkg: bcaPackage)),
        const ParsedNotif(type: TxType.income, amount: 100000, counterparty: 'A****** P****'),
      );
    });

    test('SeaBank Transfer Masuk', () {
      expect(
        parseNotification(raw('Transfer Masuk',
            'Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD pada 23 Jun 2025 10:09',
            pkg: seabankPackage)),
        const ParsedNotif(type: TxType.income, amount: 150000, counterparty: 'GOOGLE IRELAND LTD'),
      );
    });
  });

  group('semua fixture', () {
    for (final f in notifFixtures) {
      test(f.name, () {
        expect(parseNotification(raw(f.title, f.body, pkg: f.pkg)), f.expected);
      });
    }
  });

  group('nominal', () {
    int? amount(String body) => parseGenericNotification(raw('', 'Pembayaran $body berhasil'))?.amount;

    test('format Rp / IDR', () {
      expect(amount('Rp 25.000'), 25000);
      expect(amount('Rp25.000'), 25000);
      expect(amount('Rp. 25.000'), 25000);
      expect(amount('IDR 100,000.00'), 100000);
      expect(amount('IDR 100.000'), 100000);
      expect(amount('IDR100,000'), 100000);
      expect(amount('Rp 1.250.000,00'), 1250000);
      expect(amount('rp 7.500'), 7500);
      expect(amount('Rp100.00'), 100);
      expect(amount('Rp 15000'), 15000);
    });

    test('titik akhir kalimat setelah nominal bukan desimal', () {
      expect(parseGenericNotification(raw('', 'Pembayaran berhasil Rp 25.000.'))?.amount, 25000);
    });

    test('nol atau tanpa Rp/IDR → null', () {
      expect(amount('Rp 0'), isNull);
      expect(amount('IDR 0.00'), isNull);
      expect(parseGenericNotification(raw('', 'Pembayaran 25.000 berhasil')), isNull);
    });

    test('nominal di judul kalau isi tidak punya', () {
      expect(parseGenericNotification(raw('Pembayaran Rp 12.000', 'Di INDOMARET')),
          const ParsedNotif(type: TxType.expense, amount: 12000, counterparty: 'INDOMARET'));
    });
  });

  group('jenis', () {
    test('kata kunci di judul ikut diperiksa', () {
      expect(detectType('Transfer Masuk'), TxType.income);
      expect(parseGenericNotification(raw('Transfer Masuk', 'Rp 50.000 dari BUDI'))?.type, TxType.income);
    });

    test('keduanya ada → kata kunci paling awal di isi menang', () {
      expect(detectType('Pembayaran QRIS Rp 25.000 diterima merchant'), TxType.expense);
      expect(detectType('Kamu menerima pembayaran Rp 50.000 dari Sari'), TxType.income);
    });

    test('isi punya kata kunci → judul diabaikan', () {
      // Judul "Transfer Masuk" tapi isi jelas pembelian.
      expect(parseGenericNotification(raw('Transfer Masuk', 'Pembelian Rp 10.000 di TOKO A'))?.type, TxType.expense);
    });

    test('huruf besar/kecil tidak berpengaruh', () {
      expect(detectType('PEMBELIAN BERHASIL'), TxType.expense);
      expect(detectType('Dana DITERIMA'), TxType.income);
      expect(detectType('Saldo kamu'), isNull);
    });
  });

  group('lawan transaksi', () {
    test('kata utuh saja (bukan "dikirim", "kebun")', () {
      expect(findCounterparty('Paket dikirim kebun raya'), isNull);
    });

    test('kata depan setelah nominal didahulukan', () {
      expect(findCounterparty('Transfer dari HP ke rekening Rp 10.000 ke ANI', afterIndex: 36), 'ANI');
    });

    test('berhenti di pada / sebesar / tanggal / jam / koma', () {
      expect(findCounterparty('dari BUDI pada 1 Des'), 'BUDI');
      expect(findCounterparty('dari BUDI sebesar Rp 5.000'), 'BUDI');
      expect(findCounterparty('dari BUDI 23 Jun 2025'), 'BUDI');
      expect(findCounterparty('dari BUDI 10/12/2026'), 'BUDI');
      expect(findCounterparty('dari BUDI 10:09'), 'BUDI');
      expect(findCounterparty('dari BUDI, saldo kamu Rp 9.000'), 'BUDI');
    });

    test('nama berakhiran bulan tidak terpotong', () {
      expect(findCounterparty('di TOKO 99 MART'), 'TOKO 99 MART');
    });

    test('titik singkatan bukan akhir kalimat', () {
      expect(findCounterparty('dari PT. MAJU JAYA. Cek saldo'), 'PT. MAJU JAYA');
      expect(findCounterparty('dari A****** P****.'), 'A****** P****');
      expect(findCounterparty('dari Bpk. Budi'), 'Bpk. Budi');
    });

    test('kosong → null', () {
      expect(findCounterparty('Transfer ke'), isNull);
      expect(findCounterparty('Transfer ke .'), isNull);
    });
  });

  test('kata abaikan dicocokkan di awal kata', () {
    expect(parseGenericNotification(raw('Promosi', 'Pembelian Rp 5.000 di A')), isNull);
    // "gotpay" mengandung "otp" di tengah kata → tetap terbaca.
    expect(parseGenericNotification(raw('', 'Pembayaran Rp 5.000 ke GOTPAY')),
        const ParsedNotif(type: TxType.expense, amount: 5000, counterparty: 'GOTPAY'));
  });

  test('parser khusus jatuh ke parser umum untuk paket lain', () {
    expect(notifParsers.keys, containsAll([bcaPackage, seabankPackage]));
    expect(parseNotification(raw('', 'Pembelian Rp 5.000 di WARUNG', pkg: 'com.lain'))?.counterparty, 'WARUNG');
  });

  test('RawNotif.fromMap dari MethodChannel', () {
    final n = RawNotif.fromMap(const {
      'packageName': 'com.a',
      'title': 'T',
      'body': 'B',
      'postedAt': 1765350000000,
      'key': 'k1',
    });
    expect(n.packageName, 'com.a');
    expect(n.postedAt, DateTime.fromMillisecondsSinceEpoch(1765350000000));
    expect(n.key, 'k1');
    expect(RawNotif.fromMap(const {}).title, '');
  });
}
