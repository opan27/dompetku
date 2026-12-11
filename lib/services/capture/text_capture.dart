// Baca teks salinan / dibagikan (clipboard, Share Sheet) jadi transaksi —
// PRD §7.2. Memakai parser umum notifikasi (§7.1) yang sama, termasuk
// pengabaian teks non-transaksi (OTP, promo, limit, gagal, jatuh tempo).
// Fungsi murni; dites di test/unit/services/capture/.
import '../notif/notif_models.dart';
import '../notif/parsers/generic_parser.dart';

export '../notif/notif_models.dart' show TxType;

/// Hasil baca teks. [type] hanya [TxType.expense] atau [TxType.income].
class CaptureParse {
  const CaptureParse({required this.type, required this.amount, this.counterparty, required this.text});

  final TxType type;

  /// Rupiah, selalu > 0.
  final int amount;

  /// Lawan transaksi (toko / pengirim / penerima); null kalau tidak ketemu.
  final String? counterparty;

  /// Teks asli (dirapikan spasi tepinya).
  final String text;

  @override
  bool operator ==(Object other) =>
      other is CaptureParse &&
      other.type == type &&
      other.amount == amount &&
      other.counterparty == counterparty &&
      other.text == text;

  @override
  int get hashCode => Object.hash(type, amount, counterparty, text);

  @override
  String toString() => 'CaptureParse($type, $amount, $counterparty)';
}

/// Teks lebih panjang dari ini bukan pesan transaksi (artikel, chat panjang).
const maxCaptureTextLength = 2000;

/// Kata kunci tambahan untuk teks salinan yang tidak selalu berbentuk
/// notifikasi bank ("Transfer Rp50.000 ke Budi berhasil"). Dicek hanya kalau
/// parser umum tidak menemukan jenis; kata kunci paling awal menang.
const captureExpensePatterns = [
  r'transfer\s+(?:\S+\s+){0,3}ke',
  r'kirim(?:\s+uang)?\s+(?:\S+\s+){0,3}ke',
  r'bayar',
  r'dibayar',
  r'beli',
  r'tarik\s+tunai',
  r'top\s*-?\s*up',
  r'isi\s+saldo',
  r'qris',
];

const captureIncomePatterns = [
  r'transfer\s+(?:\S+\s+){0,3}dari',
  r'kiriman\s+(?:\S+\s+){0,3}dari',
  r'terima(?!\s*kasih)',
  r'dana\s+masuk',
  r'saldo\s+masuk',
  r'uang\s+masuk',
  r'refund',
];

RegExp _wordStart(List<String> alts) =>
    RegExp('(?<![\\p{L}\\p{N}])(?:${alts.join('|')})', caseSensitive: false, unicode: true);

final _expenseRe = _wordStart(captureExpensePatterns);
final _incomeRe = _wordStart(captureIncomePatterns);

/// Baca [text] jadi transaksi. null kalau bukan transaksi: wajib ada nominal
/// `Rp`/`IDR` + kata kunci transaksi; teks non-transaksi (OTP, promo, limit,
/// gagal, jatuh tempo) ditolak dengan aturan parser umum yang sama.
CaptureParse? parseCaptureText(String text) {
  final t = text.trim();
  if (t.isEmpty || t.length > maxCaptureTextLength) return null;
  final generic = parseGenericNotification(
    RawNotif(packageName: '', title: '', body: t, postedAt: DateTime.fromMillisecondsSinceEpoch(0)),
  );
  if (generic != null) {
    return CaptureParse(type: generic.type, amount: generic.amount, counterparty: generic.counterparty, text: t);
  }
  // Parser umum gagal: cek lagi dengan kata kunci tambahan (aturan nominal &
  // pengabaian tetap sama).
  if (isNonTransaction('', t)) return null;
  final amount = findAmount(t);
  if (amount == null) return null;
  final type = _captureType(t);
  if (type == null) return null;
  return CaptureParse(
    type: type,
    amount: amount.amount,
    counterparty: findCounterparty(t, afterIndex: amount.end),
    text: t,
  );
}

TxType? _captureType(String text) {
  final exp = _expenseRe.firstMatch(text)?.start;
  final inc = _incomeRe.firstMatch(text)?.start;
  if (exp == null && inc == null) return null;
  if (inc == null) return TxType.expense;
  if (exp == null) return TxType.income;
  return inc < exp ? TxType.income : TxType.expense;
}
