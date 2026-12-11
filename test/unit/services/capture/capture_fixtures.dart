// Fixture teks salinan / dibagikan untuk parseCaptureText (PRD §7.2).
import 'package:dompetku/services/capture/text_capture.dart';

class CaptureFixture {
  const CaptureFixture(this.name, this.text, {this.type, this.amount, this.counterparty});

  final String name;
  final String text;

  /// null = bukan transaksi → tidak boleh jadi draft.
  final TxType? type;
  final int? amount;
  final String? counterparty;

  bool get isTransaction => type != null;
}

const captureFixtures = [
  // ── Positif ──
  CaptureFixture(
    'myBCA (salin isi notifikasi)',
    'Pemasukan sebesar IDR 100,000.00 dari A****** P****.',
    type: TxType.income,
    amount: 100000,
    counterparty: 'A****** P****',
  ),
  CaptureFixture(
    'SeaBank transfer masuk',
    'Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD pada 23 Jun 2025 10:09',
    type: TxType.income,
    amount: 150000,
    counterparty: 'GOOGLE IRELAND LTD',
  ),
  CaptureFixture(
    'teks umum transfer keluar',
    'Transfer Rp50.000 ke Budi berhasil',
    type: TxType.expense,
    amount: 50000,
    counterparty: 'Budi',
  ),
  CaptureFixture(
    'bukti bayar QRIS dua baris',
    'Pembayaran QRIS berhasil\nRp 25.000 di WARUNG BU SRI',
    type: TxType.expense,
    amount: 25000,
    counterparty: 'WARUNG BU SRI',
  ),
  CaptureFixture(
    'kirim uang ke teman',
    'Kirim uang Rp 120.000 ke Andi sukses',
    type: TxType.expense,
    amount: 120000,
    counterparty: 'Andi',
  ),
  CaptureFixture(
    'transfer masuk dari',
    'Transfer Rp 300.000 dari Ibu sudah masuk ke rekening kamu',
    type: TxType.income,
    amount: 300000,
    counterparty: 'Ibu',
  ),
  CaptureFixture(
    'top up e-wallet',
    'Top up GoPay Rp100.000 berhasil',
    type: TxType.expense,
    amount: 100000,
  ),
  // ── Negatif ──
  CaptureFixture('OTP', 'Kode OTP kamu 123456 untuk transaksi Rp50.000. Jangan berikan ke siapa pun.'),
  CaptureFixture('promo', 'Dapatkan cashback hingga Rp50.000 untuk pembayaran pakai QRIS!'),
  CaptureFixture('info limit', 'Selamat! Limit PayLater kamu naik jadi Rp5.000.000'),
  CaptureFixture('transfer gagal', 'Transfer Rp50.000 ke Budi gagal, saldo tidak cukup'),
  CaptureFixture('jatuh tempo', 'Tagihan SPayLater Rp450.000 jatuh tempo 25 Des. Segera bayar ya'),
  CaptureFixture('teks biasa tanpa Rp', 'Nanti malam jadi makan di warung Bu Sri? Aku transfer ke kamu ya'),
  CaptureFixture('angka tanpa Rp', 'Bayar 50000 ke Budi'),
  CaptureFixture('harga tanpa kata kunci', 'Harga sepatu itu Rp350.000 lho'),
  CaptureFixture('terima kasih bukan pemasukan', 'Terima kasih sudah belanja, total Rp45.000'),
];
