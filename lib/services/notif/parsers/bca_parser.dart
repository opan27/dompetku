// Parser khusus myBCA — PRD §7.1.
import '../notif_models.dart';
import 'generic_parser.dart';

/// Paket aplikasi myBCA (cek ulang di HP lewat daftar aplikasi terpasang).
const bcaPackage = 'com.bca.mybca.omni.android';

/// Contoh: judul "Catatan Finansial", isi
/// "Pemasukan sebesar IDR 100,000.00 dari A****** P****.". Format ini sudah
/// ditangani parser umum; aturan khusus ditambah di sini kalau ada rekaman
/// notifikasi baru yang tidak terbaca.
ParsedNotif? parseBcaNotification(RawNotif n) => parseGenericNotification(n);
