import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show QueryExecutor, QueryExecutorUser, OpeningDetails;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';
import '../data/providers.dart';
import 'backup_cipher.dart';
import 'backup_format.dart';

export 'backup_format.dart' show BackupError, BackupException;

/// File backup yang baru dibuat (siap dibagikan).
@immutable
class BackupFile {
  const BackupFile({
    required this.path,
    required this.fileName,
    required this.sizeBytes,
    required this.createdAt,
    required this.encrypted,
  });

  final String path;
  final String fileName;
  final int sizeBytes;
  final DateTime createdAt;
  final bool encrypted;
}

/// Info file backup sebelum dipulihkan (tanpa dekripsi).
@immutable
class BackupInspection {
  const BackupInspection({
    required this.encrypted,
    required this.schemaVersion,
    this.createdAt,
    this.rawSqlite = false,
  });

  final bool encrypted;
  final int schemaVersion;

  /// null untuk file `.sqlite` mentah (tidak ada info waktu).
  final DateTime? createdAt;
  final bool rawSqlite;
}

/// Backup & pulihkan seluruh DB (PRD §6.11, §7).
abstract interface class BackupService {
  /// Backup berpassword bisa dibuat/dibuka.
  bool get canEncrypt;

  /// Snapshot DB → (opsional enkripsi [password]) → file `.dompetku` di
  /// folder cache app. Melempar [BackupException].
  Future<BackupFile> createBackup({String? password});

  /// Cek cepat file di [path]: bungkus, checksum, versi. Tidak mendekripsi.
  /// Melempar [BackupException].
  Future<BackupInspection> inspect(String path);

  /// Validasi penuh lalu ganti DB aktif dengan isi backup. Gagal di tahap
  /// mana pun → data lama tetap/dikembalikan. Melempar [BackupException].
  Future<void> restore(String path, {String? password});
}

/// Akses ke DB aktif & lokasi filenya (dibungkus supaya bisa dites tanpa
/// Riverpod/path_provider).
abstract interface class BackupDatabaseHost {
  /// DB yang sedang dipakai app.
  AppDatabase get current;

  /// File SQLite DB aktif.
  Future<File> databaseFile();

  /// Folder kerja sementara (cache) milik app.
  Future<Directory> workDirectory();

  /// Tutup koneksi DB aktif (sebelum filenya diganti).
  Future<void> closeCurrent();

  /// Buka koneksi baru ke [databaseFile] & kembalikan DB-nya.
  Future<AppDatabase> reopen();
}

/// Host untuk app: DB dari [dbProvider], file
/// `<documents>/dompetku.sqlite` (lokasi bawaan `driftDatabase(name: 'dompetku')`
/// di drift_flutter), folder kerja di cache.
class ProviderDatabaseHost implements BackupDatabaseHost {
  ProviderDatabaseHost(this._ref);
  final Ref _ref;

  static const dbFileName = 'dompetku.sqlite';

  @override
  AppDatabase get current => _ref.read(dbProvider);

  @override
  Future<File> databaseFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}${Platform.pathSeparator}$dbFileName');
  }

  @override
  Future<Directory> workDirectory() async {
    final tmp = await getTemporaryDirectory();
    return Directory('${tmp.path}${Platform.pathSeparator}dompetku_backup').create(recursive: true);
  }

  @override
  Future<void> closeCurrent() => _ref.read(dbProvider).close();

  @override
  Future<AppDatabase> reopen() async {
    // onDispose lama memanggil close() lagi → no-op (sudah ditutup).
    _ref.invalidate(dbProvider);
    return _ref.read(dbProvider);
  }
}

/// Implementasi berbasis file.
class FileBackupService implements BackupService {
  FileBackupService({
    required BackupDatabaseHost host,
    BackupCipher cipher = const UnavailableBackupCipher(),
    DateTime Function()? clock,
    Random? random,
    this.kdfIterations = defaultKdfIterations,
    Future<Uint8List> Function(BackupKdfRequest)? kdf,
    QueryExecutor Function(File file)? openExecutor,
  })  : _host = host,
        _cipher = cipher,
        _now = clock ?? DateTime.now,
        _random = random ?? Random.secure(),
        _kdf = kdf ?? ((req) => compute(deriveBackupKey, req)),
        _open = openExecutor ?? ((f) => NativeDatabase.createInBackground(f));

  /// Satu kali per backup/pulihkan, jadi boleh lebih berat dari PIN.
  static const defaultKdfIterations = 300000;
  static const saltLength = 16;
  static const minPasswordLength = 6;

  /// Tabel yang wajib ada di DB Dompetku (sejak skema v1).
  static const requiredTables = {'wallets', 'categories', 'transactions'};

  final BackupDatabaseHost _host;
  final BackupCipher _cipher;
  final DateTime Function() _now;
  final Random _random;
  final int kdfIterations;
  final Future<Uint8List> Function(BackupKdfRequest) _kdf;
  final QueryExecutor Function(File) _open;

  /// Khusus test: dipanggil di titik-titik pulihkan (`'migrated'`,
  /// `'swapped'`, `'reopened'`). Lempar dari sini untuk mensimulasikan gagal.
  @visibleForTesting
  Future<void> Function(String step)? debugHook;

  Future<void> _hook(String step) async {
    final hook = debugHook;
    if (hook != null) await hook(step);
  }

  @override
  bool get canEncrypt => _cipher.isAvailable;

  // ─── Buat backup ───────────────────────────────────────────────────────

  @override
  Future<BackupFile> createBackup({String? password}) async {
    if (password != null) {
      if (!_cipher.isAvailable) throw BackupException(BackupError.encryptionUnavailable);
      if (password.length < minPasswordLength) {
        throw ArgumentError.value('***', 'password', 'minimal $minPasswordLength karakter');
      }
    }
    final createdAt = _now();
    final work = await _host.workDirectory();
    final outDir = await _cleanDir(work, 'out');
    final tmpDir = await _cleanDir(work, 'tmp');
    try {
      final snapshot = File(_join(tmpDir.path, 'snapshot.sqlite'));
      final Uint8List plain;
      try {
        await _host.current.exportSnapshot(snapshot.path);
        plain = await snapshot.readAsBytes();
      } on FileSystemException catch (e) {
        throw BackupException(BackupError.io, null, e);
      }
      final schemaVersion = BackupFormat.sqliteUserVersion(plain);
      if (schemaVersion == null) throw BackupException(BackupError.corrupted);

      final Uint8List bytes;
      if (password == null) {
        final header = BackupHeader(createdAt: createdAt, schemaVersion: schemaVersion, payloadSize: plain.length);
        bytes = BackupFormat.assemble(BackupFormat.encodePrefix(header), plain);
      } else {
        final kdf = BackupKdfParams(iterations: kdfIterations, salt: _randomBytes(saltLength));
        final nonce = _randomBytes(_cipher.nonceLength);
        final header = BackupHeader(
          createdAt: createdAt,
          schemaVersion: schemaVersion,
          payloadSize: plain.length,
          kdf: kdf,
          cipherAlgorithm: _cipher.algorithm,
          nonce: nonce,
        );
        final prefix = BackupFormat.encodePrefix(header);
        final key = await _kdf(BackupKdfRequest(utf8.encode(password), kdf.salt, kdf.iterations));
        final ciphertext = await _cipher.encrypt(key: key, nonce: nonce, plaintext: plain, aad: prefix);
        bytes = BackupFormat.assemble(prefix, ciphertext);
      }

      final name = fileNameFor(createdAt);
      final out = File(_join(outDir.path, name));
      try {
        await out.writeAsBytes(bytes, flush: true);
      } on FileSystemException catch (e) {
        throw BackupException(BackupError.io, null, e);
      }
      return BackupFile(
        path: out.path,
        fileName: name,
        sizeBytes: bytes.length,
        createdAt: createdAt,
        encrypted: password != null,
      );
    } finally {
      await _deleteQuietly(tmpDir);
    }
  }

  /// `dompetku-backup-20261208-1000.dompetku`.
  static String fileNameFor(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'dompetku-backup-${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}'
        '.${BackupFormat.extension}';
  }

  // ─── Cek file ──────────────────────────────────────────────────────────

  @override
  Future<BackupInspection> inspect(String path) async {
    final parsed = BackupFormat.parse(await _read(path));
    _checkVersion(parsed.header.schemaVersion);
    return BackupInspection(
      encrypted: parsed.header.encrypted,
      schemaVersion: parsed.header.schemaVersion,
      createdAt: parsed.rawSqlite ? null : parsed.header.createdAt,
      rawSqlite: parsed.rawSqlite,
    );
  }

  // ─── Pulihkan ──────────────────────────────────────────────────────────

  @override
  Future<void> restore(String path, {String? password}) async {
    final parsed = BackupFormat.parse(await _read(path));
    final plain = await _decrypt(parsed, password);

    // Isi harus SQLite utuh dengan versi yang dikenal.
    final version = BackupFormat.sqliteUserVersion(plain);
    if (version == null) {
      throw BackupException(parsed.header.encrypted ? BackupError.corrupted : BackupError.notBackup);
    }
    if (!parsed.rawSqlite && (plain.length != parsed.header.payloadSize || version != parsed.header.schemaVersion)) {
      throw BackupException(BackupError.corrupted);
    }
    _checkVersion(version);

    final work = await _host.workDirectory();
    final tmpDir = await _cleanDir(work, 'restore');
    try {
      final candidate = File(_join(tmpDir.path, 'candidate.sqlite'));
      try {
        await candidate.writeAsBytes(plain, flush: true);
      } on FileSystemException catch (e) {
        throw BackupException(BackupError.io, null, e);
      }
      await _probe(candidate, version);

      // Mulai dari sini DB aktif ditutup; semua jalur gagal wajib reopen.
      await _host.closeCurrent();
      try {
        await _migrateCandidate(candidate);
        await _hook('migrated');
      } catch (e) {
        await _host.reopen();
        if (e is BackupException) rethrow;
        throw BackupException(BackupError.restoreFailed, null, e);
      }

      final dbFile = await _host.databaseFile();
      final rollback = File('${dbFile.path}.pre-restore');
      final swap = _SwapState();
      try {
        await _swap(candidate, dbFile, rollback, swap);
        await _hook('swapped');
        final fresh = await _host.reopen();
        // Paksa buka (+ migrasi kalau ada) supaya gagal ketahuan di sini.
        await fresh.customSelect('SELECT COUNT(*) FROM wallets').get();
        await _hook('reopened');
      } catch (e) {
        try {
          await _rollback(dbFile, rollback, swap);
        } catch (rollbackError) {
          // Sangat jarang (disk penuh?). Salinan lama tetap di *.pre-restore.
          throw BackupException(BackupError.restoreFailed,
              'Gagal memulihkan data. Tutup lalu buka lagi aplikasinya ya.', rollbackError);
        }
        throw BackupException(BackupError.restoreFailed, null, e);
      }
      await _deleteWithSidecars(rollback);
    } finally {
      await _deleteQuietly(tmpDir);
    }
  }

  Future<Uint8List> _decrypt(ParsedBackup parsed, String? password) async {
    final header = parsed.header;
    if (!header.encrypted) return parsed.payload;
    if (password == null || password.isEmpty) throw BackupException(BackupError.passwordRequired);
    if (!_cipher.isAvailable || header.cipherAlgorithm != _cipher.algorithm) {
      throw BackupException(BackupError.encryptionUnavailable);
    }
    final kdf = header.kdf!;
    final key = await _kdf(BackupKdfRequest(utf8.encode(password), kdf.salt, kdf.iterations));
    try {
      return await _cipher.decrypt(key: key, nonce: header.nonce!, ciphertext: parsed.payload, aad: parsed.prefix);
    } on BackupCipherAuthException {
      throw BackupException(BackupError.wrongPassword);
    }
  }

  void _checkVersion(int version) {
    if (version < 1) throw BackupException(BackupError.notBackup);
    if (version > _host.current.schemaVersion) throw BackupException(BackupError.newerVersion);
  }

  /// `PRAGMA integrity_check` + tabel wajib, tanpa mengubah file.
  Future<void> _probe(File file, int version) async {
    final executor = _open(file);
    try {
      await executor.ensureOpen(_ProbeUser(version));
      final check = await executor.runSelect('PRAGMA integrity_check', const []);
      final ok = check.length == 1 && check.first.values.first == 'ok';
      if (!ok) throw BackupException(BackupError.corrupted);
      final tables = await executor.runSelect("SELECT name FROM sqlite_master WHERE type = 'table'", const []);
      final names = tables.map((r) => r['name']).toSet();
      if (!names.containsAll(requiredTables)) throw BackupException(BackupError.notBackup);
    } on BackupException {
      rethrow;
    } catch (e) {
      // SqliteException "file is not a database" / "malformed" dll.
      throw BackupException(BackupError.corrupted, null, e);
    } finally {
      await executor.close();
    }
  }

  /// Jalankan migrasi app di salinan kandidat (atomik di dalam AppDatabase),
  /// jadi file yang dipasang sudah versi terbaru.
  Future<void> _migrateCandidate(File candidate) async {
    final db = AppDatabase(_open(candidate));
    try {
      await db.customSelect('SELECT 1').get();
      final fk = await db.customSelect('PRAGMA foreign_key_check').get();
      if (fk.isNotEmpty) throw BackupException(BackupError.corrupted);
    } finally {
      await db.close();
    }
  }

  static const _sidecars = ['-journal', '-wal', '-shm'];

  /// Ganti [dbFile] dengan [candidate]. Setiap saat [dbFile] berisi file
  /// lama ATAU baru yang utuh (rename atomik); salinan lama di [rollback].
  Future<void> _swap(File candidate, File dbFile, File rollback, _SwapState state) async {
    await _deleteWithSidecars(rollback);
    if (await dbFile.exists()) {
      await dbFile.copy(rollback.path);
      state.backedUp = true;
    }
    // Sisa journal/WAL milik file lama tidak boleh ikut terbaca file baru.
    for (final s in _sidecars) {
      final side = File('${dbFile.path}$s');
      if (await side.exists()) {
        await side.copy('${rollback.path}$s');
        await side.delete();
        state.movedSidecars.add(s);
      }
    }
    final staged = File('${dbFile.path}.restore-tmp');
    if (await staged.exists()) await staged.delete();
    await candidate.copy(staged.path);
    await staged.rename(dbFile.path);
    state.replaced = true;
  }

  /// Kembalikan file lama. Hanya menyalin balik kalau file aktif memang
  /// sudah diganti, supaya file lama yang masih utuh tidak tertimpa salinan
  /// yang mungkin belum lengkap.
  Future<void> _rollback(File dbFile, File rollback, _SwapState state) async {
    try {
      await _host.closeCurrent();
    } catch (_) {
      // Koneksi baru mungkin gagal dibuka; abaikan.
    }
    try {
      if (state.replaced && state.backedUp) {
        for (final s in _sidecars) {
          final side = File('${dbFile.path}$s');
          if (await side.exists()) await side.delete();
        }
        final staged = File('${dbFile.path}.restore-tmp');
        if (await staged.exists()) await staged.delete();
        await rollback.copy(staged.path);
        await staged.rename(dbFile.path);
      }
      for (final s in state.movedSidecars) {
        await File('${rollback.path}$s').copy('${dbFile.path}$s');
      }
      await _deleteWithSidecars(rollback);
    } finally {
      await _host.reopen();
    }
  }

  // ─── Util ──────────────────────────────────────────────────────────────

  Future<Uint8List> _read(String path) async {
    try {
      return await File(path).readAsBytes();
    } on FileSystemException catch (e) {
      throw BackupException(BackupError.io, null, e);
    }
  }

  Uint8List _randomBytes(int n) => Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));

  static String _join(String dir, String name) => '$dir${Platform.pathSeparator}$name';

  static Future<Directory> _cleanDir(Directory parent, String name) async {
    final dir = Directory(_join(parent.path, name));
    await _deleteQuietly(dir);
    return dir.create(recursive: true);
  }

  static Future<void> _deleteQuietly(FileSystemEntity e) async {
    try {
      if (await e.exists()) await e.delete(recursive: true);
    } on FileSystemException {
      // Sisa file sementara; dibersihkan di operasi berikutnya.
    }
  }

  static Future<void> _deleteWithSidecars(File f) async {
    for (final suffix in ['', ..._sidecars]) {
      final side = File('${f.path}$suffix');
      if (await side.exists()) await side.delete();
    }
  }
}

/// Progres [FileBackupService._swap] untuk rollback.
class _SwapState {
  bool backedUp = false;
  bool replaced = false;
  final movedSidecars = <String>[];
}

/// Membuka file kandidat tanpa migrasi: versi = versi file sendiri, jadi
/// drift tidak mengubah `user_version`.
class _ProbeUser implements QueryExecutorUser {
  _ProbeUser(this.schemaVersion);

  @override
  final int schemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}

/// Service backup untuk app; override di test.
final backupServiceProvider = Provider<BackupService>((ref) => FileBackupService(
      host: ProviderDatabaseHost(ref),
      cipher: ref.watch(backupCipherProvider),
    ));
