import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/backup_cipher.dart';
import 'package:dompetku/services/backup_format.dart';
import 'package:dompetku/services/backup_service.dart';
import 'package:drift/drift.dart' show DatabaseConnection, OpeningDetails, QueryExecutor, QueryExecutorUser;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Host berbasis file di folder sementara (pengganti dbProvider + path_provider).
class FileDbHost implements BackupDatabaseHost {
  FileDbHost(this.root) : _db = _openDb(File('${root.path}/dompetku.sqlite'));

  final Directory root;
  AppDatabase _db;
  int reopenCount = 0;

  static AppDatabase _openDb(File f) =>
      AppDatabase(DatabaseConnection(NativeDatabase(f), closeStreamsSynchronously: true));

  File get file => File('${root.path}/dompetku.sqlite');

  @override
  AppDatabase get current => _db;

  @override
  Future<File> databaseFile() async => file;

  @override
  Future<Directory> workDirectory() => Directory('${root.path}/work').create(recursive: true);

  @override
  Future<void> closeCurrent() => _db.close();

  @override
  Future<AppDatabase> reopen() async {
    reopenCount++;
    await _db.close();
    return _db = _openDb(file);
  }
}

void main() {
  late Directory root;
  late FileDbHost host;
  late FileBackupService service;

  QueryExecutor open(File f) => NativeDatabase(f);

  FileBackupService build({BackupCipher cipher = const UnavailableBackupCipher()}) => FileBackupService(
        host: host,
        cipher: cipher,
        clock: () => DateTime(2026, 12, 8, 10, 5),
        random: Random(1),
        kdfIterations: 1000,
        kdf: (req) async => deriveBackupKey(req),
        openExecutor: open,
      );

  Future<String?> nickname() => SettingsRepository(host.current).getString(SettingKeys.nickname);
  Future<void> setNickname(String v) => SettingsRepository(host.current).setString(SettingKeys.nickname, v);

  /// File backup tersimpan di luar folder kerja (folder kerja dibersihkan).
  Future<String> keep(BackupFile f) async {
    final dest = '${root.path}/picked.${BackupFormat.extension}';
    await File(f.path).copy(dest);
    return dest;
  }

  Future<String> writeBytes(String name, List<int> bytes) async {
    final f = File('${root.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  Future<void> expectError(Future<Object?> future, BackupError error) =>
      expectLater(future, throwsA(isA<BackupException>().having((e) => e.error, 'error', error)));

  setUp(() async {
    root = await Directory.systemTemp.createTemp('dompetku_backup_test');
    host = FileDbHost(root);
    service = build();
    await setNickname('Lama');
  });

  tearDown(() async {
    await host.current.close();
    await root.delete(recursive: true);
  });

  group('createBackup', () {
    test('file berformat DOMPIBAK + checksum, nama berisi tanggal', () async {
      final f = await service.createBackup();
      expect(f.fileName, 'dompetku-backup-20261208-1005.dompetku');
      expect(f.encrypted, isFalse);
      final bytes = await File(f.path).readAsBytes();
      expect(bytes.sublist(0, 8), ascii.encode('DOMPIBAK'));
      final parsed = BackupFormat.parse(bytes);
      expect(parsed.header.schemaVersion, host.current.schemaVersion);
      expect(parsed.header.createdAt, DateTime(2026, 12, 8, 10, 5));
      expect(BackupFormat.isSqlite(parsed.payload), isTrue);
    });

    test('password ditolak kalau cipher belum tersedia', () async {
      expect(service.canEncrypt, isFalse);
      await expectError(service.createBackup(password: 'rahasia1'), BackupError.encryptionUnavailable);
    });

    test('backup baru menghapus file backup sebelumnya di cache', () async {
      final a = await service.createBackup();
      final b = await service.createBackup();
      expect(a.path, b.path); // nama sama (menit sama), tetap hanya satu file
      expect(Directory(File(b.path).parent.path).listSync(), hasLength(1));
    });
  });

  group('restore', () {
    test('round-trip: data kembali ke isi backup', () async {
      final path = await keep(await service.createBackup());
      await setNickname('Baru');

      final info = await service.inspect(path);
      expect(info.encrypted, isFalse);
      expect(info.createdAt, DateTime(2026, 12, 8, 10, 5));

      await service.restore(path);
      expect(await nickname(), 'Lama');
      expect(host.reopenCount, greaterThan(0));
      // Tidak ada sisa file sementara di samping DB.
      expect(File('${host.file.path}.pre-restore').existsSync(), isFalse);
      expect(File('${host.file.path}.restore-tmp').existsSync(), isFalse);
    });

    test('file .sqlite mentah (hasil VACUUM INTO) juga bisa dipulihkan', () async {
      final raw = '${root.path}/mentah.sqlite';
      await host.current.exportSnapshot(raw);
      await setNickname('Baru');
      final info = await service.inspect(raw);
      expect(info.rawSqlite, isTrue);
      expect(info.createdAt, isNull);
      await service.restore(raw);
      expect(await nickname(), 'Lama');
    });

    test('bukan backup Dompetku ditolak, data tidak berubah', () async {
      final path = await writeBytes('foto.jpg', utf8.encode('bukan backup sama sekali, cuma teks'));
      await expectError(service.inspect(path), BackupError.notBackup);
      await expectError(service.restore(path), BackupError.notBackup);
      expect(await nickname(), 'Lama');
    });

    test('SQLite lain (bukan DB Dompetku) ditolak', () async {
      final other = File('${root.path}/lain.sqlite');
      final db = NativeDatabase(other);
      await db.ensureOpen(_User(1));
      await db.runCustom('CREATE TABLE catatan (id INTEGER PRIMARY KEY)');
      await db.close();
      await expectError(service.restore(other.path), BackupError.notBackup);
      expect(await nickname(), 'Lama');
    });

    test('file rusak (1 byte berubah) ditolak lewat checksum', () async {
      final path = await keep(await service.createBackup());
      final bytes = await File(path).readAsBytes();
      bytes[bytes.length ~/ 2] ^= 0xff;
      await File(path).writeAsBytes(bytes);
      await expectError(service.inspect(path), BackupError.corrupted);
      await expectError(service.restore(path), BackupError.corrupted);
      expect(await nickname(), 'Lama');
    });

    test('file terpotong ditolak', () async {
      final path = await keep(await service.createBackup());
      final bytes = await File(path).readAsBytes();
      final cut = await writeBytes('potong.dompetku', bytes.sublist(0, bytes.length ~/ 3));
      await expectError(service.restore(cut), BackupError.corrupted);
    });

    test('isi SQLite rusak (checksum dihitung ulang) ditolak integrity_check', () async {
      final path = await keep(await service.createBackup());
      final parsed = BackupFormat.parse(await File(path).readAsBytes());
      final payload = Uint8List.fromList(parsed.payload);
      // Rusak halaman ke-2 dst (header SQLite di halaman 1 dibiarkan).
      for (var i = 4096; i < payload.length; i++) {
        payload[i] = 0xA5;
      }
      final forged = await writeBytes('palsu.dompetku', BackupFormat.assemble(parsed.prefix, payload));
      await expectError(service.restore(forged), BackupError.corrupted);
      expect(await nickname(), 'Lama');
    });

    test('backup dari skema lebih baru ditolak', () async {
      final path = await keep(await service.createBackup());
      final parsed = BackupFormat.parse(await File(path).readAsBytes());
      final payload = Uint8List.fromList(parsed.payload);
      ByteData.sublistView(payload).setUint32(60, 99);
      final header = BackupHeader(createdAt: DateTime(2027), schemaVersion: 99, payloadSize: payload.length);
      final newer = await writeBytes(
          'baru.dompetku', BackupFormat.assemble(BackupFormat.encodePrefix(header), payload));
      await expectError(service.inspect(newer), BackupError.newerVersion);
      await expectError(service.restore(newer), BackupError.newerVersion);
      expect(await nickname(), 'Lama');
    });

    test('format file lebih baru ditolak', () async {
      final path = await keep(await service.createBackup());
      final bytes = await File(path).readAsBytes();
      ByteData.sublistView(bytes).setUint16(8, 2);
      final newer = await writeBytes('v2.dompetku', bytes);
      await expectError(service.inspect(newer), BackupError.newerVersion);
    });

    for (final step in ['migrated', 'swapped', 'reopened']) {
      test('gagal di tahap "$step" → rollback, data lama utuh', () async {
        final path = await keep(await service.createBackup());
        await setNickname('Baru');
        service.debugHook = (s) async {
          if (s == step) throw StateError('simulasi gagal $s');
        };
        await expectError(service.restore(path), BackupError.restoreFailed);
        expect(await nickname(), 'Baru');
        expect(File('${host.file.path}.pre-restore').existsSync(), isFalse);
        // DB masih bisa ditulis setelah rollback.
        await setNickname('Lagi');
        expect(await nickname(), 'Lagi');
      });
    }
  });

  group('dengan password (cipher test)', () {
    setUp(() => service = build(cipher: FakeAeadCipher()));

    test('round-trip terenkripsi', () async {
      final f = await service.createBackup(password: 'rahasia1');
      expect(f.encrypted, isTrue);
      final path = await keep(f);
      final bytes = await File(path).readAsBytes();
      // Isi SQLite tidak terbaca polos.
      expect(utf8.decode(bytes, allowMalformed: true).contains('SQLite format 3'), isFalse);
      await setNickname('Baru');

      expect((await service.inspect(path)).encrypted, isTrue);
      await service.restore(path, password: 'rahasia1');
      expect(await nickname(), 'Lama');
    });

    test('tanpa password → passwordRequired; password salah → wrongPassword', () async {
      final path = await keep(await service.createBackup(password: 'rahasia1'));
      await setNickname('Baru');
      await expectError(service.restore(path), BackupError.passwordRequired);
      await expectError(service.restore(path, password: 'rahasia2'), BackupError.wrongPassword);
      expect(await nickname(), 'Baru');
    });

    test('header diubah (checksum dihitung ulang) → ditolak tag AEAD', () async {
      final path = await keep(await service.createBackup(password: 'rahasia1'));
      final parsed = BackupFormat.parse(await File(path).readAsBytes());
      final h = parsed.header;
      final tampered = BackupHeader(
        createdAt: DateTime(2020),
        schemaVersion: h.schemaVersion,
        payloadSize: h.payloadSize,
        kdf: h.kdf,
        cipherAlgorithm: h.cipherAlgorithm,
        nonce: h.nonce,
      );
      final forged = await writeBytes(
          'ubah.dompetku', BackupFormat.assemble(BackupFormat.encodePrefix(tampered), parsed.payload));
      await expectError(service.restore(forged, password: 'rahasia1'), BackupError.wrongPassword);
    });

    test('password terlalu pendek ditolak', () {
      expect(() => service.createBackup(password: '123'), throwsArgumentError);
    });

    test('backup terenkripsi tidak bisa dibuka app tanpa cipher', () async {
      final path = await keep(await service.createBackup(password: 'rahasia1'));
      await expectError(build().restore(path, password: 'rahasia1'), BackupError.encryptionUnavailable);
    });
  });

  group('dengan password (AES-256-GCM nyata)', () {
    setUp(() => service = build(cipher: const AesGcmBackupCipher()));

    test('round-trip terenkripsi', () async {
      expect(service.canEncrypt, isTrue);
      final f = await service.createBackup(password: 'rahasia1');
      expect(f.encrypted, isTrue);
      final path = await keep(f);
      final parsed = BackupFormat.parse(await File(path).readAsBytes());
      expect(parsed.header.cipherAlgorithm, 'aes-256-gcm');
      expect(parsed.header.nonce, hasLength(12));
      expect(parsed.payload.length, parsed.header.payloadSize + 16);
      expect(BackupFormat.isSqlite(parsed.payload), isFalse);
      await setNickname('Baru');

      await service.restore(path, password: 'rahasia1');
      expect(await nickname(), 'Lama');
    });

    test('password salah → wrongPassword, data tidak berubah', () async {
      final path = await keep(await service.createBackup(password: 'rahasia1'));
      await setNickname('Baru');
      await expectError(service.restore(path, password: 'rahasia2'), BackupError.wrongPassword);
      expect(await nickname(), 'Baru');
    });

    test('ciphertext dirusak (checksum dihitung ulang) → ditolak', () async {
      final path = await keep(await service.createBackup(password: 'rahasia1'));
      final parsed = BackupFormat.parse(await File(path).readAsBytes());
      final payload = Uint8List.fromList(parsed.payload);
      payload[payload.length ~/ 2] ^= 0x01;
      final forged = await writeBytes('rusak.dompetku', BackupFormat.assemble(parsed.prefix, payload));
      await expectError(service.restore(forged, password: 'rahasia1'), BackupError.wrongPassword);
      expect(await nickname(), 'Lama');
    });
  });

  test('semua BackupError punya pesan', () {
    for (final e in BackupError.values) {
      expect(BackupException(e).message, isNotEmpty);
    }
  });
}

class _User implements QueryExecutorUser {
  _User(this.schemaVersion);
  @override
  final int schemaVersion;
  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}
