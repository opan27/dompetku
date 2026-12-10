import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Buka WhatsApp dengan pesan teks siap kirim (PRD §6.10 "Ingatkan via WA").
///
/// Aplikasi kita tidak melakukan request jaringan: tautan `wa.me` cuma
/// diserahkan ke sistem, yang membuka aplikasi WhatsApp.
abstract interface class WhatsAppLauncher {
  /// `true` kalau WhatsApp (atau penangan tautan) berhasil dibuka.
  Future<bool> send(String text, {String? phone});
}

/// Tautan `https://wa.me/<nomor>?text=<pesan>`. Tanpa [phone] → user memilih
/// kontak sendiri di WhatsApp. Nomor diawali 0 diubah ke kode negara 62.
Uri whatsAppUri(String text, {String? phone}) {
  var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('0')) digits = '62${digits.substring(1)}';
  return Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(text)}');
}

/// Implementasi lewat `url_launcher` (aplikasi eksternal).
class UrlWhatsAppLauncher implements WhatsAppLauncher {
  const UrlWhatsAppLauncher();

  @override
  Future<bool> send(String text, {String? phone}) async {
    try {
      return await launchUrl(whatsAppUri(text, phone: phone), mode: LaunchMode.externalApplication);
    } catch (_) {
      // Tidak ada aplikasi penangan / platform menolak.
      return false;
    }
  }
}

/// Override di test dengan launcher palsu.
final whatsAppLauncherProvider = Provider<WhatsAppLauncher>((ref) => const UrlWhatsAppLauncher());
