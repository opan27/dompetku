// Parser khusus SeaBank — PRD §7.1.
import '../notif_models.dart';
import 'generic_parser.dart';

/// Paket aplikasi SeaBank Indonesia.
const seabankPackage = 'id.co.bankbkemobile.digitalbank';

/// Contoh: judul "Transfer Masuk", isi "Kamu baru menerima transfer dana
/// senilai Rp150.000 dari GOOGLE IRELAND LTD pada 23 Jun 2025 10:09".
/// Format ini sudah ditangani parser umum; aturan khusus ditambah di sini
/// kalau ada rekaman notifikasi baru yang tidak terbaca.
ParsedNotif? parseSeabankNotification(RawNotif n) => parseGenericNotification(n);
