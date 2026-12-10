// Fixture teks notifikasi asli/representatif untuk parser (PRD §7.1).
// Tambah rekaman baru dari fitur "Rekam notifikasi" di sini.
import 'package:dompetku/services/notif/notif_models.dart';

class NotifFixture {
  const NotifFixture(this.name, {required this.pkg, required this.title, required this.body, this.expected});

  final String name;
  final String pkg;
  final String title;
  final String body;

  /// null = tidak terbaca → tidak boleh jadi draft/transaksi.
  final ParsedNotif? expected;
}

const notifFixtures = [
  // ── Masuk ──
  NotifFixture(
    'myBCA pemasukan (wajib)',
    pkg: 'com.bca.mybca.omni.android',
    title: 'Catatan Finansial',
    body: 'Pemasukan sebesar IDR 100,000.00 dari A****** P****.',
    expected: ParsedNotif(type: TxType.income, amount: 100000, counterparty: 'A****** P****'),
  ),
  NotifFixture(
    'SeaBank transfer masuk (wajib)',
    pkg: 'id.co.bankbkemobile.digitalbank',
    title: 'Transfer Masuk',
    body: 'Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD pada 23 Jun 2025 10:09',
    expected: ParsedNotif(type: TxType.income, amount: 150000, counterparty: 'GOOGLE IRELAND LTD'),
  ),
  NotifFixture(
    'e-wallet dana diterima',
    pkg: 'id.dana',
    title: 'Dana Diterima',
    body: 'Kamu dapat Rp 75.000 dari SARI WULANDARI.',
    expected: ParsedNotif(type: TxType.income, amount: 75000, counterparty: 'SARI WULANDARI'),
  ),
  // ── Keluar ──
  NotifFixture(
    'QRIS pembayaran di merchant',
    pkg: 'com.contoh.bank',
    title: 'Transaksi QRIS',
    body: 'Pembayaran Rp25.000 di KOPI KENANGAN berhasil',
    expected: ParsedNotif(type: TxType.expense, amount: 25000, counterparty: 'KOPI KENANGAN'),
  ),
  NotifFixture(
    'transfer keluar, nama sebelum nominal',
    pkg: 'com.contoh.bank',
    title: 'Transfer Berhasil',
    body: 'Transfer ke BUDI SANTOSO Rp 50.000 berhasil',
    expected: ParsedNotif(type: TxType.expense, amount: 50000, counterparty: 'BUDI SANTOSO'),
  ),
  NotifFixture(
    'Shopee SPayLater tanpa lawan transaksi',
    pkg: 'com.shopee.id',
    title: 'Pembayaran Berhasil',
    body: 'Pembelian dengan SPayLater sebesar Rp89.000 untuk pesanan 2412ABCD berhasil.',
    expected: ParsedNotif(type: TxType.expense, amount: 89000),
  ),
  NotifFixture(
    'myBCA pengeluaran',
    pkg: 'com.bca.mybca.omni.android',
    title: 'Catatan Finansial',
    body: 'Pembayaran sebesar IDR 45,500.00 ke PT. SUMBER ALFARIA TRIJAYA.',
    expected: ParsedNotif(type: TxType.expense, amount: 45500, counterparty: 'PT. SUMBER ALFARIA TRIJAYA'),
  ),
  NotifFixture(
    'berhasil bayar e-wallet',
    pkg: 'com.gojek.app',
    title: 'GoPay',
    body: 'Kamu berhasil bayar Rp 32.000 ke GOFOOD - AYAM GEPREK, 10 Des 12:31',
    expected: ParsedNotif(type: TxType.expense, amount: 32000, counterparty: 'GOFOOD - AYAM GEPREK'),
  ),
  // ── Tidak terbaca → null ──
  NotifFixture(
    'promo tanpa nominal',
    pkg: 'com.shopee.id',
    title: 'Flash Sale 12.12!',
    body: 'Diskon s.d. 90% hari ini, cek sekarang sebelum kehabisan',
  ),
  NotifFixture(
    'promo dengan nominal & kata kunci',
    pkg: 'com.shopee.id',
    title: 'Promo spesial',
    body: 'Dapatkan cashback Rp10.000 untuk pembelian pertama dengan SPayLater',
  ),
  NotifFixture(
    'kode OTP',
    pkg: 'com.contoh.bank',
    title: 'Kode OTP',
    body: 'Kode OTP 123456. Jangan berikan ke siapa pun termasuk petugas bank.',
  ),
  NotifFixture(
    'nominal tanpa kata kunci',
    pkg: 'com.contoh.bank',
    title: 'Info Saldo',
    body: 'Saldo kamu saat ini Rp 1.250.000',
  ),
  NotifFixture(
    'kata kunci tanpa nominal',
    pkg: 'com.contoh.bank',
    title: 'Transfer Masuk',
    body: 'Ada transfer masuk ke rekeningmu, cek aplikasi untuk detail',
  ),
  NotifFixture(
    'nominal nol',
    pkg: 'com.contoh.bank',
    title: 'Pembayaran',
    body: 'Pembayaran Rp 0 di TOKO A',
  ),
];
