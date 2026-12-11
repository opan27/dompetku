// File sementara (Q3-14): sapu hanya entri milik app di cache, sisa
// pulihkan di folder dokumen, hapus satu file tanpa melempar.
import 'dart:io';

import 'package:dompetku/services/temp_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late Directory cache;
  late Directory docs;
  late TempFiles files;

  String p(Directory d, String name) => '${d.path}${Platform.pathSeparator}$name';

  setUp(() {
    root = Directory.systemTemp.createTempSync('tempfiles_test_');
    cache = Directory(p(root, 'cache'))..createSync();
    docs = Directory(p(root, 'docs'))..createSync();
    files = TempFiles(tempDir: () async => cache, documentsDir: () async => docs);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('isAppTempName', () {
    expect(isAppTempName('dompetku_2026-12-01_2026-12-31.csv'), isTrue);
    expect(isAppTempName('dompetku_rekaman_notif_20261208_0905.txt'), isTrue);
    expect(isAppTempName('dompetku_backup'), isTrue);
    expect(isAppTempName('dompetku-backup-20261208-1000.dompetku'), isTrue);
    expect(isAppTempName('share_plus'), isTrue);
    expect(isAppTempName('file_picker'), isTrue);
    expect(isAppTempName('etilqs_123'), isFalse);
    expect(isAppTempName('foto.jpg'), isFalse);
  });

  test('sweep: hapus file & folder milik app, sisanya tetap', () async {
    File(p(cache, 'dompetku_2026-12-01_2026-12-31.xlsx')).writeAsStringSync('x');
    File(p(cache, 'dompetku_rekaman_notif_20261208_0905.txt')).writeAsStringSync('x');
    Directory(p(cache, 'dompetku_backup${Platform.pathSeparator}out')).createSync(recursive: true);
    File(p(cache, 'dompetku_backup${Platform.pathSeparator}out${Platform.pathSeparator}b.dompetku'))
        .writeAsStringSync('x');
    Directory(p(cache, 'share_plus')).createSync();
    Directory(p(cache, 'file_picker')).createSync();
    File(p(cache, 'lain.txt')).writeAsStringSync('x');

    expect(await files.sweep(), 5);
    final left = cache.listSync().map((e) => e.uri.pathSegments.lastWhere((s) => s.isNotEmpty)).toList();
    expect(left, ['lain.txt']);
  });

  test('sweep: folder cache tidak ada → 0, tidak melempar', () async {
    final missing = TempFiles(tempDir: () async => Directory(p(root, 'nggak-ada')));
    expect(await missing.sweep(), 0);
    final broken = TempFiles(tempDir: () async => throw StateError('path_provider rusak'));
    expect(await broken.sweep(), 0);
  });

  test('deleteRestoreLeftovers: hanya sisa pulihkan, DB aktif tetap', () async {
    File(p(docs, 'dompetku.sqlite')).writeAsStringSync('db');
    File(p(docs, 'dompetku.sqlite.pre-restore')).writeAsStringSync('lama');
    File(p(docs, 'dompetku.sqlite.pre-restore-wal')).writeAsStringSync('lama');
    File(p(docs, 'dompetku.sqlite.restore-tmp')).writeAsStringSync('baru');
    await files.deleteRestoreLeftovers();
    final left = docs.listSync().map((e) => e.uri.pathSegments.last).toList();
    expect(left, ['dompetku.sqlite']);
  });

  test('delete: file hilang / sudah dihapus tidak melempar', () async {
    final f = File(p(cache, 'dompetku_x.csv'))..writeAsStringSync('x');
    await files.delete(f.path);
    expect(f.existsSync(), isFalse);
    await files.delete(f.path);
  });
}
