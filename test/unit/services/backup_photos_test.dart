// Backup/restore scan struk pintar (T-45d): tabel receipts, receipt_items,
// item_category_memory & receipt_id ikut; foto struk opsional (format v2,
// ikut terenkripsi); restore menyesuaikan photo_path, membersihkan foto
// yatim; backup lama (v4) termigrasi benar. Folder dokumen = folder sementara.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dompetku/services/backup_cipher.dart';
import 'package:dompetku/services/backup_format.dart';
import 'package:dompetku/services/backup_service.dart';
import 'package:dompetku/services/ocr/receipt_photo_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../migration/generated/schema_v4.dart' as v4;
import 'fakes.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final sep = Platform.pathSeparator;
  late Directory root;
  late Directory docs;
  late FileDbHost host;
  late ReceiptPhotoStore store;
  late FileBackupService service;

  FileBackupService build({BackupCipher cipher = const UnavailableBackupCipher()}) => FileBackupService(
        host: host,
        cipher: cipher,
        clock: () => DateTime(2026, 12, 18, 10, 5),
        random: Random(1),
        kdfIterations: 1000,
        kdf: (req) async => deriveBackupKey(req),
        openExecutor: (f) => NativeDatabase(f),
        photoStore: store,
      );

  Future<Directory> receiptsDir() => store.directory();
  Future<String> photoPath(String name) async => '${(await receiptsDir()).path}$sep$name';

  Future<void> writePhoto(String name, String content) async =>
      File(await photoPath(name)).writeAsString(content, flush: true);

  /// Struk + 2 item + transaksi & piutang yang menunjuk struk + memori kategori.
  Future<int> seedReceipt({required String merchant, String? photoPath}) async {
    final id = await host.current.customInsert(
      'INSERT INTO receipts (merchant, purchased_at, wallet_id, subtotal, total, photo_path, raw_text) '
      'VALUES (?, ?, 1, 30000, 30000, ?, ?)',
      variables: [
        Variable<String>(merchant),
        Variable<int>(DateTime(2026, 12, 17, 19).millisecondsSinceEpoch ~/ 1000),
        Variable<String>(photoPath),
        Variable<String>('$merchant\nTOTAL 30.000'),
      ],
    );
    await host.current.customStatement(
        "INSERT INTO receipt_items (receipt_id, name, qty, unit_price, line_total, category_id) VALUES (?, 'Kopi', 2, 10000, 20000, 1)",
        [id]);
    await host.current.customStatement(
        "INSERT INTO receipt_items (receipt_id, name, qty, unit_price, line_total, person_name) VALUES (?, 'Roti', 1, 10000, 10000, 'Andi')",
        [id]);
    await host.current.customStatement(
        'INSERT INTO transactions (type, amount, wallet_id, category_id, date, receipt_id) VALUES (0, 20000, 1, 1, ?, ?)',
        [DateTime(2026, 12, 17, 19).millisecondsSinceEpoch ~/ 1000, id]);
    await host.current.customStatement(
        "INSERT INTO debts (person, direction, amount, receipt_id) VALUES ('Andi', 0, 10000, ?)", [id]);
    return id;
  }

  Future<List<Map<String, Object?>>> rows(String sql) async =>
      (await host.current.customSelect(sql).get()).map((r) => r.data).toList();

  Future<String> keep(BackupFile f, [String name = 'picked']) async {
    final dest = '${root.path}$sep$name.${BackupFormat.extension}';
    await File(f.path).copy(dest);
    return dest;
  }

  List<String> receiptFiles() {
    final dir = Directory('${docs.path}${sep}receipts');
    if (!dir.existsSync()) return [];
    return dir.listSync().whereType<File>().map((f) => FileBackupService.photoFileName(f.path)).toList()..sort();
  }

  Future<void> expectError(Future<Object?> future, BackupError error) =>
      expectLater(future, throwsA(isA<BackupException>().having((e) => e.error, 'error', error)));

  setUp(() async {
    root = await Directory.systemTemp.createTemp('dompetku_backup_photo_test');
    docs = Directory('${root.path}${sep}docs')..createSync();
    host = FileDbHost(root);
    store = ReceiptPhotoStore(documentsDir: () async => docs);
    service = build();
  });

  tearDown(() async {
    await host.current.close();
    await root.delete(recursive: true);
  });

  group('tabel struk ikut backup', () {
    test('backup → hapus → restore: receipts, item, memori & receipt_id utuh', () async {
      final id = await seedReceipt(merchant: 'Kopi Kenangan');
      await host.current.customStatement(
          "INSERT INTO item_category_memory (normalized_name, category_id, updated_at) VALUES ('kopi', 1, 0)");
      final path = await keep(await service.createBackup());

      await host.current.customStatement('DELETE FROM receipts');
      await host.current.customStatement('DELETE FROM item_category_memory');
      expect(await rows('SELECT * FROM receipt_items'), isEmpty); // cascade

      await service.restore(path);
      final receipts = await rows('SELECT id, merchant, total, raw_text FROM receipts');
      expect(receipts, [
        {'id': id, 'merchant': 'Kopi Kenangan', 'total': 30000, 'raw_text': 'Kopi Kenangan\nTOTAL 30.000'},
      ]);
      expect(await rows('SELECT name, person_name FROM receipt_items ORDER BY id'), [
        {'name': 'Kopi', 'person_name': null},
        {'name': 'Roti', 'person_name': 'Andi'},
      ]);
      expect(await rows('SELECT receipt_id FROM transactions'), [
        {'receipt_id': id},
      ]);
      expect(await rows('SELECT receipt_id FROM debts'), [
        {'receipt_id': id},
      ]);
      expect(await rows('SELECT normalized_name, category_id FROM item_category_memory'), [
        {'normalized_name': 'kopi', 'category_id': 1},
      ]);
    });

    test('backup lama (skema v4, format v1) termigrasi ke v6 saat restore', () async {
      final file = File('${root.path}${sep}lama.sqlite');
      final old = v4.DatabaseAtV4(NativeDatabase(file));
      await old.customStatement("INSERT INTO settings (\"key\", value) VALUES ('nickname', 'Dulu')");
      await old.customStatement(
          "INSERT INTO wallets (id, name, kind, initial_balance) VALUES (1, 'Cash', 0, 50000)");
      await old.customStatement(
          "INSERT INTO categories (id, name, type, icon, color) VALUES (1, 'Makan', 0, 'food', '#FFDCC7')");
      await old.customStatement(
          'INSERT INTO transactions (id, type, amount, wallet_id, category_id, date) VALUES (5, 0, 12000, 1, 1, 0)');
      await old.customStatement("INSERT INTO debts (id, person, direction, amount) VALUES (3, 'Budi', 0, 8000)");
      await old.close();
      final sqlite = await file.readAsBytes();
      expect(BackupFormat.sqliteUserVersion(sqlite), 4);
      final header = BackupHeader(createdAt: DateTime(2026, 11, 1), schemaVersion: 4, payloadSize: sqlite.length);
      final path = '${root.path}${sep}lama.dompetku';
      await File(path).writeAsBytes(BackupFormat.assemble(BackupFormat.encodePrefix(header), sqlite));

      await seedReceipt(merchant: 'Akan hilang', photoPath: await photoPath('sisa.jpg'));
      await writePhoto('sisa.jpg', 'yatim');

      final info = await service.inspect(path);
      expect(info.schemaVersion, 4);
      expect(info.hasPhotos, isFalse);
      await service.restore(path);

      expect(host.current.schemaVersion, 6);
      expect((await host.current.customSelect('PRAGMA user_version').getSingle()).data.values.first, 6);
      expect(await rows('SELECT id, amount, receipt_id FROM transactions'), [
        {'id': 5, 'amount': 12000, 'receipt_id': null},
      ]);
      expect(await rows('SELECT id, receipt_id FROM debts'), [
        {'id': 3, 'receipt_id': null},
      ]);
      expect(await rows('SELECT * FROM receipts'), isEmpty);
      expect(await rows('SELECT * FROM receipt_items'), isEmpty);
      expect(await rows('SELECT * FROM item_category_memory'), isEmpty);
      // Ganti semua: foto dari data sebelumnya tidak dirujuk lagi → dihapus.
      expect(receiptFiles(), isEmpty);
    });
  });

  group('foto struk', () {
    test('toggle mati: format v1, foto tidak ikut', () async {
      await seedReceipt(merchant: 'A', photoPath: await photoPath('100.jpg'));
      await writePhoto('100.jpg', 'foto-A');
      final f = await service.createBackup();
      expect(f.photoCount, 0);
      final bytes = await File(f.path).readAsBytes();
      expect(ByteData.sublistView(bytes).getUint16(8), 1);
      final parsed = BackupFormat.parse(bytes);
      expect(parsed.header.photoBytes, isNull);
      expect(parsed.payload.length, parsed.header.payloadSize);
    });

    test('toggle nyala tapi tidak ada foto → tetap format v1', () async {
      await seedReceipt(merchant: 'Tanpa foto');
      await seedReceipt(merchant: 'Foto hilang', photoPath: await photoPath('hilang.jpg'));
      final f = await service.createBackup(includePhotos: true);
      expect(f.photoCount, 0);
      expect(BackupFormat.parse(await File(f.path).readAsBytes()).header.photoBytes, isNull);
    });

    test('toggle nyala: format v2, hanya foto yang dirujuk & ada di folder struk', () async {
      await seedReceipt(merchant: 'A', photoPath: await photoPath('100.jpg'));
      await seedReceipt(merchant: 'B', photoPath: await photoPath('200.jpg'));
      await seedReceipt(merchant: 'Hilang', photoPath: await photoPath('300.jpg'));
      // Path di luar folder struk tidak pernah dibaca.
      final outside = File('${root.path}${sep}rahasia.jpg')..writeAsStringSync('bukan struk');
      await seedReceipt(merchant: 'Luar', photoPath: outside.path);
      await writePhoto('100.jpg', 'foto-A');
      await writePhoto('200.jpg', 'foto-B');
      await writePhoto('yatim.jpg', 'tidak dirujuk');

      final f = await service.createBackup(includePhotos: true);
      expect(f.photoCount, 2);
      final bytes = await File(f.path).readAsBytes();
      expect(ByteData.sublistView(bytes).getUint16(8), 2);
      final parsed = BackupFormat.parse(bytes);
      final size = parsed.header.payloadSize;
      expect(parsed.payload.length, size + parsed.header.photoBytes!);
      expect(BackupFormat.isSqlite(parsed.payload), isTrue);
      final photos = BackupPhotoBundle.decode(Uint8List.sublistView(parsed.payload, size));
      expect({for (final p in photos) p.name: utf8.decode(p.bytes)}, {'100.jpg': 'foto-A', '200.jpg': 'foto-B'});
      expect((await service.inspect(await keep(f))).hasPhotos, isTrue);
    });

    test('restore di HP baru: foto ditulis ke folder struk, photo_path disesuaikan', () async {
      // photo_path dari HP lama (folder dokumen beda).
      await seedReceipt(merchant: 'A', photoPath: '/data/user/0/lama/app_flutter/receipts/100.jpg');
      await writePhoto('100.jpg', 'foto-A');
      final path = await keep(await service.createBackup(includePhotos: true));

      // "HP baru": folder struk kosong.
      await Directory('${docs.path}${sep}receipts').delete(recursive: true);
      await host.current.customStatement('DELETE FROM receipts');

      await service.restore(path);
      final restored = await rows('SELECT photo_path FROM receipts');
      expect(restored, [
        {'photo_path': await photoPath('100.jpg')},
      ]);
      expect(File(await photoPath('100.jpg')).readAsStringSync(), 'foto-A');
      expect(receiptFiles(), ['100.jpg']);
    });

    test('foto tidak ikut backup: tetap dipakai kalau ada di HP, NULL kalau tidak', () async {
      await seedReceipt(merchant: 'Ada', photoPath: '/hp/lama/receipts/100.jpg');
      await seedReceipt(merchant: 'Hilang', photoPath: await photoPath('200.jpg'));
      await seedReceipt(merchant: 'Nama aneh', photoPath: await photoPath('..'));
      final path = await keep(await service.createBackup());
      await writePhoto('100.jpg', 'foto-A');

      await service.restore(path);
      expect(await rows('SELECT merchant, photo_path FROM receipts ORDER BY id'), [
        {'merchant': 'Ada', 'photo_path': await photoPath('100.jpg')},
        {'merchant': 'Hilang', 'photo_path': null},
        {'merchant': 'Nama aneh', 'photo_path': null},
      ]);
    });

    test('ganti semua: foto yatim di folder struk dibersihkan', () async {
      await seedReceipt(merchant: 'Lama', photoPath: await photoPath('100.jpg'));
      await writePhoto('100.jpg', 'foto-lama');
      final path = await keep(await service.createBackup(includePhotos: true));

      await seedReceipt(merchant: 'Baru', photoPath: await photoPath('200.jpg'));
      await writePhoto('200.jpg', 'foto-baru');
      await writePhoto('300.jpg.part', 'sisa tulis');

      await service.restore(path);
      expect(receiptFiles(), ['100.jpg']);
      expect(await rows('SELECT merchant FROM receipts'), [
        {'merchant': 'Lama'},
      ]);
    });

    test('nama bentrok dengan foto lain berisi beda → disimpan dengan nama baru', () async {
      await seedReceipt(merchant: 'Dari backup', photoPath: await photoPath('100.jpg'));
      await writePhoto('100.jpg', 'foto-backup');
      final path = await keep(await service.createBackup(includePhotos: true));
      await writePhoto('100.jpg', 'foto-lain');

      await service.restore(path);
      final restored = (await rows('SELECT photo_path FROM receipts')).single['photo_path']! as String;
      expect(restored, await photoPath('100_r1.jpg'));
      expect(File(restored).readAsStringSync(), 'foto-backup');
      // Foto lama tidak dirujuk lagi → ikut dibersihkan.
      expect(receiptFiles(), ['100_r1.jpg']);
    });

    for (final step in ['migrated', 'swapped', 'reopened']) {
      test('gagal di tahap "$step" → foto yang baru ditulis dibuang, data & foto lama utuh', () async {
        await seedReceipt(merchant: 'Backup', photoPath: await photoPath('100.jpg'));
        await writePhoto('100.jpg', 'foto-backup');
        final path = await keep(await service.createBackup(includePhotos: true));
        await host.current.customStatement('DELETE FROM receipts');
        await File(await photoPath('100.jpg')).delete();
        await seedReceipt(merchant: 'Sekarang', photoPath: await photoPath('200.jpg'));
        await writePhoto('200.jpg', 'foto-sekarang');

        service.debugHook = (s) async {
          if (s == step) throw StateError('simulasi gagal $s');
        };
        await expectError(service.restore(path), BackupError.restoreFailed);
        expect(receiptFiles(), ['200.jpg']);
        expect(await rows('SELECT merchant, photo_path FROM receipts'), [
          {'merchant': 'Sekarang', 'photo_path': await photoPath('200.jpg')},
        ]);
      });
    }

    test('dengan password: foto ikut terenkripsi & kembali utuh', () async {
      service = build(cipher: const AesGcmBackupCipher());
      await seedReceipt(merchant: 'A', photoPath: await photoPath('100.jpg'));
      await writePhoto('100.jpg', 'FOTO-STRUK-RAHASIA');
      final f = await service.createBackup(password: 'rahasia1', includePhotos: true);
      expect(f.encrypted, isTrue);
      expect(f.photoCount, 1);
      final path = await keep(f);
      final bytes = await File(path).readAsBytes();
      expect(utf8.decode(bytes, allowMalformed: true).contains('FOTO-STRUK-RAHASIA'), isFalse);
      expect(utf8.decode(bytes, allowMalformed: true).contains('100.jpg'), isFalse);
      final parsed = BackupFormat.parse(bytes);
      expect(parsed.payload.length, parsed.header.payloadSize + parsed.header.photoBytes! + 16);

      await Directory('${docs.path}${sep}receipts').delete(recursive: true);
      await expectError(service.restore(path, password: 'salah123'), BackupError.wrongPassword);
      expect(receiptFiles(), isEmpty);
      await service.restore(path, password: 'rahasia1');
      expect(File(await photoPath('100.jpg')).readAsStringSync(), 'FOTO-STRUK-RAHASIA');
    });

    test('bagian foto rusak (checksum dihitung ulang) → ditolak, data tidak berubah', () async {
      await seedReceipt(merchant: 'A', photoPath: await photoPath('100.jpg'));
      await writePhoto('100.jpg', 'foto-A');
      final path = await keep(await service.createBackup(includePhotos: true));
      final parsed = BackupFormat.parse(await File(path).readAsBytes());
      final payload = Uint8List.sublistView(parsed.payload, 0, parsed.payload.length - 1);
      final forged = '${root.path}${sep}rusak.dompetku';
      await File(forged).writeAsBytes(BackupFormat.assemble(parsed.prefix, payload));
      await host.current.customStatement("UPDATE receipts SET merchant = 'Sekarang'");
      await expectError(service.restore(forged), BackupError.corrupted);
      expect(await rows('SELECT merchant FROM receipts'), [
        {'merchant': 'Sekarang'},
      ]);
    });
  });

  group('BackupFormat & BackupPhotoBundle', () {
    test('bundle round-trip', () {
      final photos = [
        BackupPhoto('1.jpg', Uint8List.fromList([1, 2, 3])),
        BackupPhoto('2_r1.jpg', Uint8List(0)),
      ];
      final decoded = BackupPhotoBundle.decode(BackupPhotoBundle.encode(photos));
      expect(decoded.map((p) => p.name), ['1.jpg', '2_r1.jpg']);
      expect(decoded.first.bytes, [1, 2, 3]);
      expect(decoded.last.bytes, isEmpty);
      expect(BackupPhotoBundle.decode(BackupPhotoBundle.encode(const [])), isEmpty);
    });

    test('nama file tidak aman / terpotong / sisa byte → corrupted', () {
      for (final name in ['../x.jpg', 'a/b.jpg', r'a\b.jpg', '.hidden', '..', '']) {
        expect(BackupPhotoBundle.isSafeName(name), isFalse, reason: name);
        final bytes = BackupPhotoBundle.encode([BackupPhoto(name, Uint8List(1))]);
        expect(() => BackupPhotoBundle.decode(bytes), throwsA(isA<BackupException>()), reason: name);
      }
      final ok = BackupPhotoBundle.encode([BackupPhoto('1.jpg', Uint8List(4))]);
      expect(() => BackupPhotoBundle.decode(Uint8List.sublistView(ok, 0, ok.length - 1)),
          throwsA(isA<BackupException>()));
      expect(() => BackupPhotoBundle.decode(Uint8List.fromList([...ok, 0])), throwsA(isA<BackupException>()));
      final dup = BackupPhotoBundle.encode([BackupPhoto('1.jpg', Uint8List(1)), BackupPhoto('1.jpg', Uint8List(1))]);
      expect(() => BackupPhotoBundle.decode(dup), throwsA(isA<BackupException>()));
    });

    test('versi format di prefix harus cocok dengan header', () {
      final v1 = BackupHeader(createdAt: DateTime(2026), schemaVersion: 5, payloadSize: 1);
      final v2 = BackupHeader(createdAt: DateTime(2026), schemaVersion: 5, payloadSize: 1, photoBytes: 4);
      expect(v1.formatVersion, 1);
      expect(v2.formatVersion, 2);
      expect(BackupHeader.fromJson(v2.toJson())!.photoBytes, 4);
      // Header v2 dibungkus prefix bertanda v1 → corrupted.
      final prefix = BackupFormat.encodePrefix(v2);
      ByteData.sublistView(prefix).setUint16(8, 1);
      final forged = BackupFormat.assemble(prefix, Uint8List(5));
      expect(() => BackupFormat.parse(forged), throwsA(isA<BackupException>()));
      expect(BackupHeader.fromJson({...v1.toJson(), 'photoBytes': -1}), isNull);
    });
  });
}
