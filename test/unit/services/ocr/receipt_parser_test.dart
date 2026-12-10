import 'package:dompetku/services/amount_text.dart';
import 'package:dompetku/services/ocr/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const indomaret = '''
PT. INDOMARCO PRISMATAMA
NPWP 01.337.994.6-092.000
JL. MARGONDA RAYA NO. 12 DEPOK
10.12.26-14:32 2.0.31 IDM-1234/KSR/01
AQUA 600ML      2   3,500    7,000
INDOMIE GRG     3   3,100    9,300
CHITATO 68G     1   9,200    9,200
HARGA JUAL :            25,500
TOTAL :                 25,500
TUNAI :                 50,000
KEMBALI :               24,500
PPN :                    2,527
TERIMA KASIH
''';

const alfamart = '''
ALFAMART
PT. SUMBER ALFARIA TRIJAYA, TBK
ALFA TOWER LT.10-12 TANGERANG
NPWP: 01.336.238.9-054.000
Bon 1A2B3C Kasir: SITI
ROTI TAWAR         1      15.900
SUSU UHT 1L        2      38.000
Total Item 3
Total Belanja             53.900
Anda Hemat                 4.100
Tunai                    100.000
Kembalian                 46.100
Tgl. 10-12-2026 09:15:22
''';

const warungKopi = '''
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

void main() {
  group('parseAmountToken', () {
    test('berbagai format', () {
      expect(parseAmountToken('Rp 25.000'), 25000);
      expect(parseAmountToken('25.000'), 25000);
      expect(parseAmountToken('25,000'), 25000);
      expect(parseAmountToken('25.000,00'), 25000);
      expect(parseAmountToken('IDR 100,000.00'), 100000);
      expect(parseAmountToken('Rp1.250.000'), 1250000);
      expect(parseAmountToken('150000'), 150000);
      expect(parseAmountToken('Rp. 7.500'), 7500);
      expect(parseAmountToken('abc'), isNull);
    });
  });

  group('parseReceiptText', () {
    test('Indomaret: TOTAL, bukan TUNAI/KEMBALI; merek dari baris PT', () {
      final r = parseReceiptText(indomaret);
      expect(r.total, 25500);
      expect(r.merchant, 'Indomaret');
      expect(r.rawText, indomaret);
    });

    test('Alfamart: Total Belanja, abaikan Total Item & Hemat', () {
      final r = parseReceiptText(alfamart);
      expect(r.total, 53900);
      expect(r.merchant, 'Alfamart');
    });

    test('warung kopi: Grand Total dengan desimal ,00; nama baris pertama', () {
      final r = parseReceiptText(warungKopi);
      expect(r.total, 59400);
      expect(r.merchant, 'KEDAI KOPI SENJA');
    });

    test('label & angka di baris terpisah', () {
      final r = parseReceiptText('WARUNG BU SRI\nNasi rames 15.000\nTOTAL\n15.000\nTUNAI\n20.000');
      expect(r.total, 15000);
      expect(r.merchant, 'WARUNG BU SRI');
    });

    test('tanpa kata kunci: angka uang terbesar selain tunai/kembalian', () {
      final r = parseReceiptText('Toko Maju Jaya\nBeras 5kg 72.500\nMinyak 2L 38,000\nTunai 150.000\nKembali 39.500');
      expect(r.total, 72500);
      expect(r.merchant, 'Toko Maju Jaya');
    });

    test('nomor telepon & jam tidak dianggap total', () {
      final r = parseReceiptText('Bakso Pak Kumis\nTelp 021.555.1234\n12:45\nBakso urat 25.000');
      expect(r.total, 25000);
    });

    test('merchant melewati alamat & tanggal', () {
      final r = parseReceiptText('10/12/2026\nJl. Sudirman No. 1\nSate Madura Cak Ri\nTOTAL 30.000');
      expect(r.merchant, 'Sate Madura Cak Ri');
      expect(r.total, 30000);
    });

    test('teks kosong / tanpa angka', () {
      final r = parseReceiptText('');
      expect(r.total, isNull);
      expect(r.merchant, isNull);
      expect(parseReceiptText('Terima kasih\natas kunjungan').total, isNull);
    });
  });

  group('joinOcrLines', () {
    test('kolom label & angka yang sejajar digabung per baris', () {
      final text = joinOcrLines(const [
        // Blok label
        OcrLine('TOTAL', left: 10, top: 100, bottom: 120),
        OcrLine('TUNAI', left: 10, top: 130, bottom: 150),
        // Blok angka (urutan blok terpisah, sedikit miring)
        OcrLine('25,500', left: 300, top: 102, bottom: 121),
        OcrLine('50,000', left: 300, top: 131, bottom: 152),
        OcrLine('INDOMARET', left: 50, top: 10, bottom: 30),
      ]);
      expect(text, 'INDOMARET\nTOTAL  25,500\nTUNAI  50,000');
      expect(parseReceiptText(text).total, 25500);
    });
  });
}
