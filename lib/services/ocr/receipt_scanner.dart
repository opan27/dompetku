// Scan struk: kamera/galeri (image_picker) + ML Kit Text Recognition
// on-device (model Latin ikut di APK, tanpa unduhan/jaringan) — T-32.
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'receipt_parser.dart';

export 'package:image_picker/image_picker.dart' show ImageSource;

export 'receipt_parser.dart';

abstract interface class ReceiptScanner {
  /// false (web/desktop/test) → tombol "Scan struk" disembunyikan.
  bool get isSupported;

  /// Ambil foto struk dari [source] lalu baca total & nama toko.
  /// null = user batal memilih/memotret.
  Future<ReceiptScanResult?> scan(ImageSource source);
}

class MlKitReceiptScanner implements ReceiptScanner {
  MlKitReceiptScanner({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  bool get isSupported => true;

  @override
  Future<ReceiptScanResult?> scan(ImageSource source) async {
    // Lebar 2000 px cukup untuk teks struk dan hemat memori.
    final file = await _picker.pickImage(source: source, maxWidth: 2000, imageQuality: 90);
    if (file == null) return null;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(file.path));
      final lines = [
        for (final b in result.blocks)
          for (final l in b.lines)
            OcrLine(l.text, left: l.boundingBox.left, top: l.boundingBox.top, bottom: l.boundingBox.bottom),
      ];
      return parseReceiptText(joinOcrLines(lines));
    } finally {
      await recognizer.close();
      // Salinan foto di cache app tidak perlu disimpan.
      try {
        await File(file.path).delete();
      } catch (_) {}
    }
  }
}

/// Platform tanpa ML Kit (web/desktop/test).
class UnsupportedReceiptScanner implements ReceiptScanner {
  const UnsupportedReceiptScanner();

  @override
  bool get isSupported => false;

  @override
  Future<ReceiptScanResult?> scan(ImageSource source) async => null;
}

/// Override di test dengan scanner palsu.
final receiptScannerProvider = Provider<ReceiptScanner>((ref) {
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) return MlKitReceiptScanner();
  return const UnsupportedReceiptScanner();
});
