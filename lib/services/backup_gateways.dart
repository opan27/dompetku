import 'dart:ui' show Offset, PlatformDispatcher, Rect;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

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

/// Share sheet sistem lewat `share_plus` (Android: Intent chooser + FileProvider
/// milik plugin; iOS: UIActivityViewController). Tanpa jaringan.
class SharePlusGateway implements ShareGateway {
  SharePlusGateway([SharePlus? sharePlus]) : _share = sharePlus ?? SharePlus.instance;

  final SharePlus _share;

  @override
  bool get isAvailable => true;

  @override
  Future<ShareOutcome> shareFile(String path, {required String mimeType, String? subject, String? text}) async {
    final result = await _share.share(ShareParams(
      files: [XFile(path, mimeType: mimeType)],
      subject: subject,
      text: text,
      // iPad wajib punya titik asal popover; tengah layar sudah cukup.
      sharePositionOrigin: _screenCenter(),
    ));
    return switch (result.status) {
      ShareResultStatus.success => ShareOutcome.shared,
      ShareResultStatus.dismissed => ShareOutcome.dismissed,
      ShareResultStatus.unavailable => ShareOutcome.unknown,
    };
  }

  static Rect? _screenCenter() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return null;
    final view = views.first;
    final size = view.physicalSize / view.devicePixelRatio;
    if (size.isEmpty) return null;
    return Rect.fromCenter(center: size.center(Offset.zero), width: 1, height: 1);
  }
}

/// Pemilih file sistem lewat `file_picker` (Android: SAF/GET_CONTENT;
/// iOS: UIDocumentPicker). File disalin plugin ke cache app.
class FilePickerGatewayImpl implements FilePickerGateway {
  const FilePickerGatewayImpl();

  @override
  bool get isAvailable => true;

  @override
  Future<String?> pickFile() async {
    // FileType.any: ekstensi .dompetku tidak dikenal sistem, jadi filter
    // ekstensi justru menyembunyikan file-nya di sebagian HP. Validasi isi
    // dilakukan BackupService.inspect.
    final result = await FilePicker.pickFiles(type: FileType.any, withData: false);
    if (result == null || result.files.isEmpty) return null;
    return result.files.single.path;
  }
}

/// Gateway kosong (plugin tidak tersedia): tombol tampil nonaktif.
class UnavailableShareGateway implements ShareGateway {
  const UnavailableShareGateway();

  @override
  bool get isAvailable => false;

  @override
  Future<ShareOutcome> shareFile(String path,
          {required String mimeType, String? subject, String? text}) =>
      throw UnsupportedError('Bagikan file tidak tersedia.');
}

/// Gateway kosong (plugin tidak tersedia): tombol tampil nonaktif.
class UnavailableFilePickerGateway implements FilePickerGateway {
  const UnavailableFilePickerGateway();

  @override
  bool get isAvailable => false;

  @override
  Future<String?> pickFile() => throw UnsupportedError('Pilih file tidak tersedia.');
}

/// Override di test dengan gateway palsu.
final shareGatewayProvider = Provider<ShareGateway>((ref) => SharePlusGateway());

/// Override di test dengan gateway palsu.
final filePickerGatewayProvider = Provider<FilePickerGateway>((ref) => const FilePickerGatewayImpl());
