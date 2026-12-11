// Parser umum notifikasi bank / e-wallet / paylater — PRD §7.1.
// Fungsi murni; dites dengan fixture di test/unit/services/notif/.
import '../../amount_text.dart';
import '../notif_models.dart';

/// Kata kunci pemasukan (huruf kecil). "cashback" hanya lolos kalau ada
/// penanda sukses (lihat [softIgnorePatterns]), mis. "Cashback Rp5.000 masuk".
const incomeKeywords = ['pemasukan', 'diterima', 'transfer masuk', 'menerima', 'cashback'];

/// Kata kunci pengeluaran (huruf kecil).
const expenseKeywords = ['pembayaran', 'berhasil bayar', 'transfer ke', 'pembelian', 'paylater'];

/// Notifikasi yang cocok pola ini TIDAK PERNAH jadi transaksi, walau ada
/// nominal + kata kunci (Q3-7). Dicocokkan di awal kata, tanpa beda huruf
/// besar/kecil ("promosi" ikut, "gotpay" tidak kena "otp").
const ignorePatterns = [
  // Promo / penawaran.
  r'promo', r'dapatkan', r'voucher', r'kupon', r'penawaran', r'flash\s*sale',
  // OTP / kode rahasia.
  r'otp', r'kode\s+verifikasi', r'kode\s+rahasia', r'kode\s+keamanan', r'one[\s-]time\s+password',
  r'jangan\s+(?:berikan|bagikan|sebarkan)',
  // Transaksi tidak terjadi.
  r'gagal', r'dibatalkan', r'ditolak', r'tidak\s+berhasil', r'belum\s+berhasil',
  // Info limit naik.
  r'kenaikan\s+limit', r'naik(?:kan)?\s+limit', r'limit\s+(?:\S+\s+){0,3}(?:naik|bertambah|meningkat)',
  r'limit\s+baru',
];

/// Pola yang biasanya bukan transaksi (pengingat tagihan, iklan diskon/
/// cashback), KECUALI isi/judul memuat penanda sukses [successPattern] —
/// mis. "Pembayaran tagihan Rp500.000 berhasil. Jatuh tempo berikutnya …"
/// atau "Cashback Rp5.000 masuk" tetap transaksi.
const softIgnorePatterns = [
  r'jatuh\s+tempo', r'pengingat', r'segera\s+bayar', r'belum\s+(?:dibayar|bayar)', r'jangan\s+lupa\s+bayar',
  r'diskon', r'cashback', r'hingga\s+(?:rp|idr)', r's\.?\s?d\.?\s+(?:rp|idr)', r's/d',
];

/// Penanda transaksi benar-benar terjadi.
const successPattern = r'berhasil|sukses|masuk|diterima|telah\s+(?:dibayar|diterima|ditambahkan|dikreditkan)|lunas';

RegExp _wordStart(String alt) =>
    RegExp('(?<![\\p{L}\\p{N}])(?:$alt)', caseSensitive: false, unicode: true);

final _ignoreRe = _wordStart(ignorePatterns.join('|'));
final _softIgnoreRe = _wordStart(softIgnorePatterns.join('|'));
// Kata utuh: "masukkan kode" bukan penanda sukses.
final _successRe = RegExp('(?<![\\p{L}\\p{N}])(?:$successPattern)(?![\\p{L}])', caseSensitive: false, unicode: true);

/// Notifikasi bukan transaksi (promo, OTP, gagal, limit naik, pengingat)?
bool isNonTransaction(String title, String body) {
  final text = '$title\n$body';
  if (_ignoreRe.hasMatch(text)) return true;
  return _softIgnoreRe.hasMatch(text) && !_successRe.hasMatch(text);
}

/// Nominal wajib diawali `Rp`/`Rp.`/`IDR` (spasi opsional) supaya kode OTP,
/// nomor rekening, dan tanggal tidak terbaca sebagai uang.
final _amountRe = RegExp('(?<![A-Za-z])(?:Rp\\.?|IDR)\\s*$amountNumberPattern', caseSensitive: false);

/// Nominal pertama (`Rp`/`IDR` + angka) di [text] beserta posisi akhirnya;
/// null kalau tidak ada atau 0. Dipakai juga oleh catat dari clipboard/Share.
({int amount, int end})? findAmount(String text) {
  final m = _amountRe.firstMatch(text);
  if (m == null) return null;
  final amount = amountFromIntegerPart(m.group(1)!);
  if (amount == null || amount <= 0) return null;
  return (amount: amount, end: m.end);
}

/// Kata depan utuh sebelum lawan transaksi.
final _prepRe = RegExp(r'(?<![\p{L}\p{N}])(dari|ke|di)(?![\p{L}\p{N}])', caseSensitive: false, unicode: true);

const _months = 'jan|feb|mar|apr|mei|may|jun|jul|agu|agt|aug|sep|okt|oct|nov|des|dec';

/// Penanda akhir lawan transaksi (selain titik akhir kalimat).
final _stopRe = RegExp(
  r'\s+(?:pada|sebesar|senilai|berhasil|sukses|telah|sudah|via|melalui|dengan|untuk|tanggal|tgl)(?![\p{L}\p{N}])'
  r'|\s*(?<![A-Za-z])(?:Rp\.?|IDR)\s*\d'
  r'|\s+\d{1,2}[\s/-](?:' '$_months' r'|\d{1,2})(?![\p{L}])'
  r'|\s+\d{1,2}[:.]\d{2}(?!\d)'
  r'|\s+\d{4}-\d{2}-\d{2}'
  r'|[,;!?\n(]',
  caseSensitive: false,
  unicode: true,
);

/// Singkatan yang titiknya bukan akhir kalimat ("PT. ABC").
const _abbreviations = {'pt', 'cv', 'tbk', 'ud', 'jl', 'no', 'dr', 'ir', 'hj', 'h', 'st', 'bpk', 'ibu', 'sdr'};

/// Parser umum. Aturan:
/// - **Nominal**: kemunculan pertama `Rp`/`IDR` + angka di isi (lalu judul).
///   "IDR 100,000.00" / "Rp 25.000,00" → desimal dibuang. 0 → null.
/// - **Jenis**: kata kunci dicari di isi dulu; kalau isi memuat kata kunci
///   masuk DAN keluar, yang posisinya paling awal di isi yang menang
///   ("Pembayaran ... diterima merchant" → keluar; "Kamu menerima pembayaran"
///   → masuk). Isi tanpa kata kunci → judul (aturan sama). Tidak ada → null.
/// - **Lawan transaksi**: teks setelah kata utuh "dari"/"ke"/"di" — yang
///   pertama SETELAH nominal; kalau tidak ada, yang pertama di isi. Berhenti
///   sebelum " pada ", " sebesar", "Rp", tanggal/jam, koma, atau titik akhir
///   kalimat (titik + spasi/akhir teks, bukan singkatan seperti "PT.").
ParsedNotif? parseGenericNotification(RawNotif n) {
  final body = n.body.trim();
  final title = n.title.trim();
  if (isNonTransaction(title, body)) return null;

  final amountMatch = _amountRe.firstMatch(body);
  final m = amountMatch ?? _amountRe.firstMatch(title);
  if (m == null) return null;
  final amount = amountFromIntegerPart(m.group(1)!);
  if (amount == null || amount <= 0) return null;

  final type = detectType(body) ?? detectType(title);
  if (type == null) return null;

  return ParsedNotif(
    type: type,
    amount: amount,
    counterparty: findCounterparty(body, afterIndex: amountMatch?.end),
  );
}

/// Jenis transaksi dari kata kunci di [text]; kata kunci paling awal menang.
TxType? detectType(String text) {
  final lower = text.toLowerCase();
  int first(List<String> keys) {
    var best = -1;
    for (final k in keys) {
      final i = lower.indexOf(k);
      if (i >= 0 && (best < 0 || i < best)) best = i;
    }
    return best;
  }

  final inc = first(incomeKeywords);
  final exp = first(expenseKeywords);
  if (inc < 0 && exp < 0) return null;
  if (exp < 0) return TxType.income;
  if (inc < 0) return TxType.expense;
  return inc < exp ? TxType.income : TxType.expense;
}

/// Lawan transaksi di [text] (lihat [parseGenericNotification]).
String? findCounterparty(String text, {int? afterIndex}) {
  final preps = _prepRe.allMatches(text).toList();
  if (preps.isEmpty) return null;
  final prep = (afterIndex == null ? null : preps.where((p) => p.start >= afterIndex).firstOrNull) ?? preps.first;

  final rest = text.substring(prep.end);
  var end = rest.length;
  final stop = _stopRe.firstMatch(rest);
  if (stop != null) end = stop.start;
  final period = _sentenceEnd(rest);
  if (period != null && period < end) end = period;

  final cp = rest.substring(0, end).trim().replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'[\s:\-–]+$'), '');
  if (cp.isEmpty) return null;
  return cp.length > 60 ? cp.substring(0, 60).trimRight() : cp;
}

/// Posisi titik akhir kalimat pertama di [s]: titik yang diikuti spasi atau
/// akhir teks, kecuali setelah singkatan ("PT. ABC"). Nama bersensor
/// "A****** P****." tetap dianggap akhir kalimat.
int? _sentenceEnd(String s) {
  for (final m in RegExp(r'\.(?=\s|$)').allMatches(s)) {
    final word = RegExp(r'([A-Za-z]+)$').firstMatch(s.substring(0, m.start))?.group(1)?.toLowerCase();
    final atEnd = s.substring(m.end).trim().isEmpty;
    if (!atEnd && word != null && _abbreviations.contains(word)) continue;
    return m.start;
  }
  return null;
}
