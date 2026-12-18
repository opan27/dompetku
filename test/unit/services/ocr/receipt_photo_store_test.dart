// Foto struk (T-45a): simpan ke <documents>/receipts/, hapus aman.
// Folder dokumen diinjeksi (folder sementara), bukan folder app sungguhan.
import 'dart:io';

import 'package:dompetku/services/ocr/receipt_photo_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late Directory docs;
  late ReceiptPhotoStore store;
  final sep = Platform.pathSeparator;

  setUp(() {
    root = Directory.systemTemp.createTempSync('receipt_photo_test_');
    docs = Directory('${root.path}${sep}docs')..createSync();
    store = ReceiptPhotoStore(documentsDir: () async => docs, clock: () => DateTime(2026, 12, 18, 14, 2));
  });

  tearDown(() => root.deleteSync(recursive: true));

  File src(String name, [String content = 'jpeg']) => File('${root.path}$sep$name')..writeAsStringSync(content);

  test('save: salin ke documents/receipts/<timestamp>.jpg, sumber tetap ada', () async {
    final s = src('pick.jpg', 'foto-1');
    final path = await store.save(s.path);
    final stamp = DateTime(2026, 12, 18, 14, 2).millisecondsSinceEpoch;
    expect(path, '${docs.path}${sep}receipts$sep$stamp.jpg');
    expect(File(path).readAsStringSync(), 'foto-1');
    expect(s.existsSync(), isTrue);
  });

  test('save dua kali di milidetik sama → nama unik', () async {
    final a = await store.save(src('a.jpg', 'A').path);
    final b = await store.save(src('b.jpg', 'B').path);
    expect(a, isNot(b));
    expect(File(a).readAsStringSync(), 'A');
    expect(File(b).readAsStringSync(), 'B');
  });

  test('delete: hapus foto; null/hilang diam saja', () async {
    final path = await store.save(src('a.jpg').path);
    await store.delete(path);
    expect(File(path).existsSync(), isFalse);
    await store.delete(path);
    await store.delete(null);
    await store.delete('');
  });

  test('delete menolak file di luar folder struk', () async {
    final outside = src('penting.db');
    await store.delete(outside.path);
    expect(outside.existsSync(), isTrue);
    final dir = await store.directory();
    await store.delete('${dir.path}$sep..$sep..${sep}penting.db');
    expect(outside.existsSync(), isTrue);
  });
}
