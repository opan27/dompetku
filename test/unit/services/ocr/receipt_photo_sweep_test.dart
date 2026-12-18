// Sapu foto struk yatim (QA Q45-4b): file di <documents>/receipts/ yang
// tidak dirujuk DB & lebih tua dari minAge dihapus (termasuk `.part`);
// foto scan yang masih di-Review (baru) dibiarkan. Folder = folder sementara.
import 'dart:io';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/services/ocr/receipt_photo_store.dart';
import 'package:dompetku/services/ocr/receipt_photo_sweeper.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sep = Platform.pathSeparator;
  final now = DateTime(2026, 12, 18, 14, 0);
  late Directory root;
  late Directory docs;
  late ReceiptPhotoStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('receipt_sweep_test_');
    docs = Directory('${root.path}${sep}docs')..createSync();
    store = ReceiptPhotoStore(documentsDir: () async => docs, clock: () => now);
  });

  tearDown(() => root.deleteSync(recursive: true));

  String dirPath() => '${docs.path}${sep}receipts';

  /// Tulis file di folder struk dengan waktu ubah `now - age`.
  Future<File> photo(String name, Duration age) async {
    final f = File('${(await store.directory()).path}$sep$name');
    await f.writeAsString('jpeg-$name', flush: true);
    await f.setLastModified(now.subtract(age));
    return f;
  }

  List<String> names() =>
      Directory(dirPath()).listSync().map((e) => ReceiptPhotoStore.fileNameOf(e.path)).toList()..sort();

  group('ReceiptPhotoStore.sweepOrphans', () {
    test('file dirujuk aman walau tua; yatim tua dihapus', () async {
      final kept = await photo('1.jpg', const Duration(days: 3));
      await photo('2.jpg', const Duration(hours: 1));
      final n = await store.sweepOrphans({kept.path});
      expect(n, 1);
      expect(names(), ['1.jpg']);
    });

    test('dicocokkan per nama file (awalan path beda antar-perangkat)', () async {
      await photo('1.jpg', const Duration(days: 3));
      await store.sweepOrphans({'/data/user/0/lain/app_flutter/receipts/1.jpg'});
      expect(names(), ['1.jpg']);
    });

    test('yatim baru (< minAge) dibiarkan: foto scan yang sedang di-Review', () async {
      await photo('review.jpg', const Duration(minutes: 2));
      await photo('lama.jpg', const Duration(minutes: 11));
      expect(await store.sweepOrphans(const {}), 1);
      expect(names(), ['review.jpg']);
    });

    test('minAge bisa diatur; Duration.zero = hapus semua yatim', () async {
      await photo('a.jpg', const Duration(minutes: 2));
      await photo('b.jpg', Duration.zero);
      expect(await store.sweepOrphans(const {}, minAge: const Duration(minutes: 1)), 1);
      expect(names(), ['b.jpg']);
      expect(await store.sweepOrphans(const {}, minAge: Duration.zero), 1);
      expect(names(), isEmpty);
    });

    test('sisa .part ikut disapu (kecuali masih baru)', () async {
      await photo('1.jpg', const Duration(days: 1));
      await photo('2.jpg.part', const Duration(hours: 1));
      await photo('3.jpg.part', const Duration(seconds: 5));
      await store.sweepOrphans({'1.jpg'});
      expect(names(), ['1.jpg', '3.jpg.part']);
    });

    test('folder tidak ada: aman, tidak membuat folder', () async {
      expect(await store.sweepOrphans(const {}), 0);
      expect(Directory(dirPath()).existsSync(), isFalse);
    });

    test('subfolder di dalam folder struk tidak disentuh', () async {
      final sub = Directory('${(await store.directory()).path}${sep}sub')..createSync();
      expect(await store.sweepOrphans(const {}, minAge: Duration.zero), 0);
      expect(sub.existsSync(), isTrue);
    });

    test('folder dokumen gagal dibaca: tidak melempar', () async {
      final broken = ReceiptPhotoStore(documentsDir: () async => throw const FileSystemException('x'));
      expect(await broken.sweepOrphans(const {}), 0);
    });
  });

  group('ReceiptPhotoSweeper (start app)', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true)));
    tearDown(() => db.close());

    Future<void> receipt(String? photoPath) => db.customInsert(
          'INSERT INTO receipts (merchant, purchased_at, wallet_id, subtotal, total, photo_path, raw_text) '
          "VALUES ('Toko', 0, 1, 1000, 1000, ?, 'x')",
          variables: [Variable<String>(photoPath)],
        );

    test('hanya foto yang dirujuk receipts.photo_path yang dipertahankan', () async {
      final a = await photo('a.jpg', const Duration(days: 1));
      await photo('b.jpg', const Duration(days: 1));
      await photo('c.jpg', const Duration(minutes: 1));
      await receipt(a.path);
      await receipt(null);
      final n = await ReceiptPhotoSweeper(db, store).run();
      expect(n, 1);
      expect(names(), ['a.jpg', 'c.jpg']);
    });

    test('DB gagal dibaca: tidak melempar & tidak menghapus apa pun', () async {
      await photo('a.jpg', const Duration(days: 1));
      // Query gagal (tabel tidak ada) → jangan anggap "tidak ada rujukan".
      await db.customStatement('PRAGMA foreign_keys = OFF');
      await db.customStatement('ALTER TABLE receipts RENAME TO receipts_lama');
      expect(await ReceiptPhotoSweeper(db, store).run(), 0);
      expect(names(), ['a.jpg']);
    });
  });
}
