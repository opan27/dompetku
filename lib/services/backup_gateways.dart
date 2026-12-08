import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hasil membuka share sheet.
enum ShareOutcome {
  /// User memilih tujuan (aplikasi/penyimpanan).
  shared,

  /// User menutup share sheet tanpa memilih.
  dismissed,

  /// Platform tidak memberi tahu hasilnya.
  unknown,
}

/// Membagikan file lewat share sheet sistem (simpan ke Drive/WA/Files —
/// dipilih user sendiri, app tidak mengirim apa pun ke internet).
abstract interface class ShareGateway {
  /// false = tombol "Buat backup" dinonaktifkan.
  bool get isAvailable;

  Future<ShareOutcome> shareFile(
    String path, {
    required String mimeType,
    String? subject,
    String? text,
  });
}

/// Memilih satu file dari penyimpanan untuk dipulihkan.
abstract interface class FilePickerGateway {
  /// false = tombol "Pulihkan dari file" dinonaktifkan.
  bool get isAvailable;

  /// Path lokal yang bisa dibaca app (salinan di cache bila perlu);
  /// null = user batal.
  Future<String?> pickFile();
}

/// Stub sampai plugin share sheet disetujui (lihat laporan T-15).
class UnavailableShareGateway implements ShareGateway {
  const UnavailableShareGateway();

  @override
  bool get isAvailable => false;

  @override
  Future<ShareOutcome> shareFile(String path,
          {required String mimeType, String? subject, String? text}) =>
      throw UnsupportedError('Bagikan file butuh plugin share sheet (mis. share_plus) yang belum disetujui.');
}

/// Stub sampai plugin pemilih file disetujui (lihat laporan T-15).
class UnavailableFilePickerGateway implements FilePickerGateway {
  const UnavailableFilePickerGateway();

  @override
  bool get isAvailable => false;

  @override
  Future<String?> pickFile() =>
      throw UnsupportedError('Pilih file butuh plugin pemilih file (mis. file_picker) yang belum disetujui.');
}

/// Override di test dengan gateway palsu.
final shareGatewayProvider = Provider<ShareGateway>((ref) => const UnavailableShareGateway());

/// Override di test dengan gateway palsu.
final filePickerGatewayProvider = Provider<FilePickerGateway>((ref) => const UnavailableFilePickerGateway());
