// scanSmart (T-45a): kompres 1600/75, simpan foto, OCR berposisi → ParsedReceipt.
// Kamera & ML Kit diganti fungsi palsu; folder dokumen = folder sementara.
import 'dart:io';

import 'package:dompetku/services/ocr/fake_receipt_scanner.dart';
import 'package:dompetku/services/ocr/receipt_scanner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late ReceiptPhotoStore store;
  final sep = Platform.pathSeparator;

  setUp(() {
    root = Directory.systemTemp.createTempSync('receipt_scan_test_');
    final docs = Directory('${root.path}${sep}docs')..createSync();
    store = ReceiptPhotoStore(documentsDir: () async => docs);
  });

  tearDown(() => root.deleteSync(recursive: true));

  OcrElement el(String t, double left, double top) =>
      OcrElement(t, left: left, top: top, right: left + 120, bottom: top + 20, confidence: 0.95);

  test('foto dikompres, disimpan, salinan cache dihapus, struk terurai', () async {
    final picked = File('${root.path}${sep}cache.jpg')..writeAsStringSync('jpeg');
    final pickArgs = <Object?>[];
    String? ocrPath;
    final scanner = MlKitReceiptScanner(
      photoStore: store,
      pick: (source, {maxWidth, maxHeight, quality}) async {
        pickArgs.addAll([source, maxWidth, maxHeight, quality]);
        return picked.path;
      },
      recognize: (path) async {
        ocrPath = path;
        return [el('TOKO ABC', 50, 10), el('Roti tawar', 10, 60), el('16.900', 300, 63), el('TOTAL', 10, 90), el('16.900', 300, 92)];
      },
    );
    final r = await scanner.scanSmart(ImageSource.camera);
    expect(pickArgs, [ImageSource.camera, 1600.0, 1600.0, 75]);
    expect(r, isNotNull);
    expect(r!.photoPath, isNotNull);
    expect(r.photoPath, contains('${sep}receipts$sep'));
    expect(File(r.photoPath!).existsSync(), isTrue);
    expect(ocrPath, r.photoPath);
    expect(picked.existsSync(), isFalse, reason: 'salinan image_picker di cache dibuang');
    expect(r.parsed.merchant, 'TOKO ABC');
    expect(r.parsed.items.single.lineTotal, 16900);
    expect(r.parsed.total, 16900);
  });

  test('batal memotret → null, tanpa file', () async {
    final scanner = MlKitReceiptScanner(
      photoStore: store,
      pick: (source, {maxWidth, maxHeight, quality}) async => null,
      recognize: (_) async => fail('OCR tidak boleh jalan'),
    );
    expect(await scanner.scanSmart(ImageSource.gallery), isNull);
  });

  test('OCR error → dilempar, foto tersimpan ikut dihapus', () async {
    final picked = File('${root.path}${sep}cache.jpg')..writeAsStringSync('jpeg');
    final scanner = MlKitReceiptScanner(
      photoStore: store,
      pick: (source, {maxWidth, maxHeight, quality}) async => picked.path,
      recognize: (_) async => throw Exception('ML Kit rusak'),
    );
    await expectLater(scanner.scanSmart(ImageSource.camera), throwsException);
    expect((await store.directory()).listSync(), isEmpty);
  });

  test('tidak ada teks → ScannedReceipt kosong, bukan error', () async {
    final picked = File('${root.path}${sep}cache.jpg')..writeAsStringSync('jpeg');
    final scanner = MlKitReceiptScanner(
      photoStore: store,
      pick: (source, {maxWidth, maxHeight, quality}) async => picked.path,
      recognize: (_) async => const [],
    );
    final r = await scanner.scanSmart(ImageSource.camera);
    expect(r!.parsed.items, isEmpty);
    expect(r.photoPath, isNotNull);
  });

  test('UnsupportedReceiptScanner & FakeReceiptScanner', () async {
    const u = UnsupportedReceiptScanner();
    expect(u.isSupported, isFalse);
    expect(await u.scanSmart(ImageSource.camera), isNull);

    final f = FakeReceiptScanner.fromText('TOKO ABC\nRoti tawar 16.900\nTOTAL 16.900', photoPath: '/x.jpg');
    final r = await f.scanSmart(ImageSource.gallery);
    expect(f.sources, [ImageSource.gallery]);
    expect(r!.parsed.total, 16900);
    expect(r.photoPath, '/x.jpg');
    f.error = Exception('x');
    await expectLater(f.scanSmart(ImageSource.camera), throwsException);
  });
}
