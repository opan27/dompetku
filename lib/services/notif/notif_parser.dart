// Registri parser notifikasi: parser khusus per paket dulu, lalu parser umum.
import 'notif_models.dart';
import 'parsers/bca_parser.dart';
import 'parsers/generic_parser.dart';
import 'parsers/seabank_parser.dart';

export 'notif_models.dart';

typedef NotifParser = ParsedNotif? Function(RawNotif n);

/// Parser khusus per nama paket. Tambah aplikasi baru: buat file di
/// `parsers/` + fixture test, lalu daftarkan di sini.
const Map<String, NotifParser> notifParsers = {
  bcaPackage: parseBcaNotification,
  seabankPackage: parseSeabankNotification,
};

/// Baca notifikasi jadi transaksi. null = tidak terbaca (tanpa nominal atau
/// tanpa jenis) → TIDAK boleh jadi draft maupun transaksi.
ParsedNotif? parseNotification(RawNotif n) {
  final special = notifParsers[n.packageName];
  if (special != null) {
    final r = special(n);
    if (r != null) return r;
  }
  return parseGenericNotification(n);
}
