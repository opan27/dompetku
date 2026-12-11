// OCR on-device untuk gambar yang dibagikan (Share Sheet, PRD §7.2): ML Kit
// Text Recognition Latin (model ikut di APK, tanpa unduhan/jaringan), sama
// dengan scan struk (T-32).
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../ocr/receipt_parser.dart' show OcrLine, joinOcrLines;

abstract interface class ImageTextReader {
  /// Teks di gambar [path] (baris disusun seperti struk); null kalau tidak
  /// didukung. File TIDAK dihapus di sini (urusan pemanggil).
  Future<String?> readText(String path);
}

class MlKitImageTextReader implements ImageTextReader {
  const MlKitImageTextReader();

  @override
  Future<String?> readText(String path) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(path));
      return joinOcrLines([
        for (final b in result.blocks)
          for (final l in b.lines)
            OcrLine(l.text, left: l.boundingBox.left, top: l.boundingBox.top, bottom: l.boundingBox.bottom),
      ]);
    } finally {
      await recognizer.close();
    }
  }
}

/// Platform tanpa ML Kit (web/desktop/test).
class UnsupportedImageTextReader implements ImageTextReader {
  const UnsupportedImageTextReader();

  @override
  Future<String?> readText(String path) async => null;
}

/// Override di test dengan pembaca palsu.
final imageTextReaderProvider = Provider<ImageTextReader>((ref) {
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) return const MlKitImageTextReader();
  return const UnsupportedImageTextReader();
});
