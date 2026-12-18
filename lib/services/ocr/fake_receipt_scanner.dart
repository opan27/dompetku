// Scanner palsu untuk test widget/unit (dan layar dev). Tanpa kamera & OCR.
import '../../features/receipt/parser/receipt_parser.dart' show parseReceiptLines;
import 'receipt_scanner.dart';

class FakeReceiptScanner implements ReceiptScanner {
  FakeReceiptScanner({this.smartResult, this.quickResult, this.error, this.supported = true});

  /// Scanner yang mengurai [text] struk (tiap baris = satu baris struk).
  factory FakeReceiptScanner.fromText(String text, {String? photoPath}) =>
      FakeReceiptScanner(smartResult: ScannedReceipt(parsed: parseReceiptLines(text), photoPath: photoPath));

  /// Hasil [scanSmart]; null = user batal.
  ScannedReceipt? smartResult;

  /// Hasil [scan] (mode cepat); null = user batal.
  ReceiptScanResult? quickResult;

  /// Kalau diisi, kedua metode melempar ini.
  Object? error;
  final bool supported;

  /// Sumber yang diminta, berurutan.
  final sources = <ImageSource>[];

  @override
  bool get isSupported => supported;

  @override
  Future<ReceiptScanResult?> scan(ImageSource source) async {
    sources.add(source);
    if (error != null) throw error!;
    return quickResult;
  }

  @override
  Future<ScannedReceipt?> scanSmart(ImageSource source) async {
    sources.add(source);
    if (error != null) throw error!;
    return smartResult;
  }
}
