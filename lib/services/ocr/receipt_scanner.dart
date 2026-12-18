// Scan struk: kamera/galeri (image_picker) + ML Kit Text Recognition
// on-device (model Latin ikut di APK, tanpa unduhan/jaringan) — T-32, T-45.
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../features/receipt/parser/receipt_parser.dart' as smart;
import 'receipt_parser.dart';
import 'receipt_photo_store.dart';

export 'package:image_picker/image_picker.dart' show ImageSource;

export '../../features/receipt/parser/receipt_models.dart';
export 'receipt_parser.dart';
export 'receipt_photo_store.dart';

/// Hasil scan pintar: struk terurai + foto yang sudah disimpan.
class ScannedReceipt {
  const ScannedReceipt({required this.parsed, this.photoPath});

  final smart.ParsedReceipt parsed;

  /// File di `<documents>/receipts/`; null kalau foto gagal disimpan.
  /// Kalau user batal di layar Review, pemanggil wajib menghapusnya lewat
  /// [ReceiptPhotoStore.delete].
  final String? photoPath;
}

abstract interface class ReceiptScanner {
  /// false (web/desktop/test) → tombol "Scan struk" disembunyikan.
  bool get isSupported;

  /// Mode cepat: ambil foto struk dari [source] lalu baca total & nama toko.
  /// null = user batal memilih/memotret.
  Future<ReceiptScanResult?> scan(ImageSource source);

  /// Mode pintar: foto (dikompres ≤ 1600 px, JPEG 75%) disimpan ke folder
  /// struk, lalu dibaca per item. null = user batal; error OCR dilempar
  /// (foto yang sudah tersimpan ikut dihapus). Struk yang tidak terbaca tetap
  /// menghasilkan [ScannedReceipt] dengan item kosong.
  Future<ScannedReceipt?> scanSmart(ImageSource source);
}

/// Ambil foto → path file sementara (null = batal).
typedef PickReceiptImage = Future<String?> Function(ImageSource source, {double? maxWidth, double? maxHeight, int? quality});

/// OCR berposisi dari file gambar.
typedef RecognizeReceiptImage = Future<List<smart.OcrElement>> Function(String path);

class MlKitReceiptScanner implements ReceiptScanner {
  /// [pick] & [recognize] bisa diganti di test; default image_picker + ML Kit.
  MlKitReceiptScanner({
    ImagePicker? picker,
    ReceiptPhotoStore? photoStore,
    PickReceiptImage? pick,
    RecognizeReceiptImage? recognize,
  })  : _picker = picker ?? ImagePicker(),
        _photoStore = photoStore ?? ReceiptPhotoStore(),
        _pickOverride = pick,
        _recognizeOverride = recognize;

  final ImagePicker _picker;
  final ReceiptPhotoStore _photoStore;
  final PickReceiptImage? _pickOverride;
  final RecognizeReceiptImage? _recognizeOverride;

  /// Sisi terpanjang foto struk yang disimpan & kualitas JPEG (spec §6).
  static const smartMaxSide = 1600.0;
  static const smartQuality = 75;

  @override
  bool get isSupported => true;

  Future<String?> _pick(ImageSource source, {double? maxWidth, double? maxHeight, int? quality}) async {
    final o = _pickOverride;
    if (o != null) return o(source, maxWidth: maxWidth, maxHeight: maxHeight, quality: quality);
    final file = await _picker.pickImage(source: source, maxWidth: maxWidth, maxHeight: maxHeight, imageQuality: quality);
    return file?.path;
  }

  Future<List<smart.OcrElement>> _recognize(String path) async {
    final o = _recognizeOverride;
    if (o != null) return o(path);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(path));
      return [
        for (final b in result.blocks)
          for (final l in b.lines)
            smart.OcrElement(
              l.text,
              left: l.boundingBox.left,
              top: l.boundingBox.top,
              right: l.boundingBox.right,
              bottom: l.boundingBox.bottom,
              confidence: l.confidence,
            ),
      ];
    } finally {
      await recognizer.close();
    }
  }

  @override
  Future<ReceiptScanResult?> scan(ImageSource source) async {
    // Lebar 2000 px cukup untuk teks struk dan hemat memori.
    final path = await _pick(source, maxWidth: 2000, quality: 90);
    if (path == null) return null;
    try {
      final elements = await _recognize(path);
      final lines = [
        for (final e in elements) OcrLine(e.text, left: e.left, top: e.top, bottom: e.bottom),
      ];
      return parseReceiptText(joinOcrLines(lines));
    } finally {
      // Salinan foto di cache app tidak perlu disimpan.
      await _deleteQuietly(path);
    }
  }

  @override
  Future<ScannedReceipt?> scanSmart(ImageSource source) async {
    final picked = await _pick(source, maxWidth: smartMaxSide, maxHeight: smartMaxSide, quality: smartQuality);
    if (picked == null) return null;
    String? photoPath;
    try {
      try {
        photoPath = await _photoStore.save(picked);
      } catch (e) {
        // Foto opsional: struk tetap dibaca walau gagal disimpan.
        debugPrint('Simpan foto struk gagal: $e');
      }
      final elements = await _recognize(photoPath ?? picked);
      return ScannedReceipt(parsed: smart.parseReceipt(elements), photoPath: photoPath);
    } catch (_) {
      await _photoStore.delete(photoPath);
      rethrow;
    } finally {
      await _deleteQuietly(picked);
    }
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }
}

/// Platform tanpa ML Kit (web/desktop/test).
class UnsupportedReceiptScanner implements ReceiptScanner {
  const UnsupportedReceiptScanner();

  @override
  bool get isSupported => false;

  @override
  Future<ReceiptScanResult?> scan(ImageSource source) async => null;

  @override
  Future<ScannedReceipt?> scanSmart(ImageSource source) async => null;
}

/// Override di test dengan scanner palsu (mis. [FakeReceiptScanner]).
final receiptScannerProvider = Provider<ReceiptScanner>((ref) {
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    return MlKitReceiptScanner(photoStore: ref.watch(receiptPhotoStoreProvider));
  }
  return const UnsupportedReceiptScanner();
});
