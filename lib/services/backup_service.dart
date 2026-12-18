import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show QueryExecutor, QueryExecutorUser, OpeningDetails, Variable;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';
import '../data/providers.dart';
import 'backup_cipher.dart';
import 'backup_executor.dart';
import 'backup_format.dart';
import 'ocr/receipt_photo_store.dart';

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
    this.photoCount = 0,
  });

  final String path;
  final String fileName;
  final int sizeBytes;
  final DateTime createdAt;
  final bool encrypted;

  /// Jumlah foto struk yang ikut di dalam file.
  final int photoCount;
}

/// Info file backup sebelum dipulihkan (tanpa dekripsi).
@immutable
class BackupInspection {
  const BackupInspection({
    required this.encrypted,
    required this.schemaVersion,
    this.createdAt,
    this.rawSqlite = false,
    this.hasPhotos = false,
  });

  final bool encrypted;
  final int schemaVersion;

  /// File berisi foto struk (format v2).
  final bool hasPhotos;

  /// null untuk file `.sqlite` mentah (tidak ada info waktu).
  final DateTime? createdAt;
  final bool rawSqlite;
}

/// Backup & pulihkan seluruh DB (PRD §6.11, §7).
abstract interface class BackupService {
  /// Backup berpassword bisa dibuat/dibuka.
  bool get canEncrypt;

  /// Snapshot DB (+ foto struk bila [includePhotos]) → (opsional enkripsi
  /// [password]) → file `.dompetku` di folder cache app. Melempar
  /// [BackupException].
  Future<BackupFile> createBackup({String? password, bool includePhotos = false});

  /// Cek cepat file di [path]: bungkus, checksum, versi. Tidak mendekripsi.
  /// Melempar [BackupException].
  Future<BackupInspection> inspect(String path);

  /// Validasi penuh lalu ganti DB aktif dengan isi backup. Foto struk di
  /// backup ditulis ke folder struk, `photo_path` disesuaikan (NULL kalau
  /// fotonya tidak ada), foto yang tidak dirujuk lagi dihapus. Gagal di
  /// tahap mana pun → data lama tetap/dikembalikan. Melempar [BackupException].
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
    ReceiptPhotoStore? photoStore,
  })  : _host = host,
        _photos = photoStore ?? ReceiptPhotoStore(),
        _cipher = cipher,
        _now = clock ?? DateTime.now,
        _random = random ?? Random.secure(),
        _kdf = kdf ?? ((req) => compute(deriveBackupKey, req)),
        _open = openExecutor ?? openBackupExecutor;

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
  final ReceiptPhotoStore _photos;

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
  Future<BackupFile> createBackup({String? password, bool includePhotos = false}) async {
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
      final Uint8List sqlite;
      var photos = const <BackupPhoto>[];
      try {
        await _host.current.exportSnapshot(snapshot.path);
        sqlite = await snapshot.readAsBytes();
        if (includePhotos) photos = await _collectPhotos();
      } on FileSystemException catch (e) {
        throw BackupException(BackupError.io, null, e);
      }
      final schemaVersion = BackupFormat.sqliteUserVersion(sqlite);
      if (schemaVersion == null) throw BackupException(BackupError.corrupted);

      // Tanpa foto → format v1 (bisa dibuka app versi lama).
      final Uint8List plain;
      int? photoBytes;
      if (photos.isEmpty) {
        plain = sqlite;
      } else {
        final bundle = BackupPhotoBundle.encode(photos);
        photoBytes = bundle.length;
        plain = Uint8List(sqlite.length + bundle.length)
          ..setAll(0, sqlite)
          ..setAll(sqlite.length, bundle);
      }

      final Uint8List bytes;
      if (password == null) {
        final header = BackupHeader(
          createdAt: createdAt,
          schemaVersion: schemaVersion,
          payloadSize: sqlite.length,
          photoBytes: photoBytes,
        );
        bytes = BackupFormat.assemble(BackupFormat.encodePrefix(header), plain);
      } else {
        final kdf = BackupKdfParams(iterations: kdfIterations, salt: _randomBytes(saltLength));
        final nonce = _randomBytes(_cipher.nonceLength);
        final header = BackupHeader(
          createdAt: createdAt,
          schemaVersion: schemaVersion,
          payloadSize: sqlite.length,
          kdf: kdf,
          cipherAlgorithm: _cipher.algorithm,
          nonce: nonce,
          photoBytes: photoBytes,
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
        photoCount: photos.length,
      );
    } finally {
      await _deleteQuietly(tmpDir);
    }
  }

  /// Foto struk yang dirujuk DB aktif & ada di folder struk. Hanya file di
  /// folder struk yang dibaca (path di DB tidak dipercaya).
  Future<List<BackupPhoto>> _collectPhotos() async {
    final rows = await _host.current
        .customSelect("SELECT DISTINCT photo_path FROM receipts WHERE photo_path IS NOT NULL AND photo_path <> ''")
        .get();
    if (rows.isEmpty) return const [];
    final dir = await _photos.directory();
    final photos = <BackupPhoto>[];
    final seen = <String>{};
    for (final row in rows) {
      final name = photoFileName(row.read<String>('photo_path'));
      if (!BackupPhotoBundle.isSafeName(name) || !seen.add(name)) continue;
      final file = File(_join(dir.path, name));
      if (!await file.exists()) continue;
      photos.add(BackupPhoto(name, await file.readAsBytes()));
    }
    return photos;
  }

  /// Nama file dari path foto (pemisah `/` atau `\\`).
  @visibleForTesting
  static String photoFileName(String path) => ReceiptPhotoStore.fileNameOf(path);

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
      hasPhotos: (parsed.header.photoBytes ?? 0) > 0,
    );
  }

  // ─── Pulihkan ──────────────────────────────────────────────────────────

  @override
  Future<void> restore(String path, {String? password}) async {
    final parsed = BackupFormat.parse(await _read(path));
    final decrypted = await _decrypt(parsed, password);
    final (plain, photos) = _split(parsed, decrypted);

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
      // Foto baru yang sudah ditulis dicatat di [placed] supaya bisa dibuang.
      final placed = <File>[];
      await _host.closeCurrent();
      try {
        await _migrateCandidate(candidate, photos, placed);
        await _hook('migrated');
      } catch (e) {
        await _discard(placed);
        await _host.reopen();
        if (e is BackupException) rethrow;
        throw BackupException(BackupError.restoreFailed, null, e);
      }

      final dbFile = await _host.databaseFile();
      final rollback = File('${dbFile.path}.pre-restore');
      final swap = _SwapState();
      final AppDatabase fresh;
      try {
        await _swap(candidate, dbFile, rollback, swap);
        await _hook('swapped');
        fresh = await _host.reopen();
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
        // DB lama kembali → foto baru tidak dirujuk siapa pun.
        await _discard(placed);
        throw BackupException(BackupError.restoreFailed, null, e);
      }
      await _deleteWithSidecars(rollback);
      await _sweepOrphanPhotos(fresh);
    } finally {
      await _deleteQuietly(tmpDir);
    }
  }

  /// Pisahkan plaintext jadi SQLite + foto (format v2).
  (Uint8List, List<BackupPhoto>) _split(ParsedBackup parsed, Uint8List plain) {
    final photoBytes = parsed.header.photoBytes;
    if (photoBytes == null) return (plain, const []);
    final size = parsed.header.payloadSize;
    if (plain.length != size + photoBytes) throw BackupException(BackupError.corrupted);
    return (
      Uint8List.sublistView(plain, 0, size),
      BackupPhotoBundle.decode(Uint8List.sublistView(plain, size)),
    );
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
  /// jadi file yang dipasang sudah versi terbaru. Lalu pasang foto struk &
  /// sesuaikan `photo_path` di kandidat.
  Future<void> _migrateCandidate(File candidate, List<BackupPhoto> photos, List<File> placed) async {
    final db = AppDatabase(_open(candidate));
    try {
      await db.customSelect('SELECT 1').get();
      final fk = await db.customSelect('PRAGMA foreign_key_check').get();
      if (fk.isNotEmpty) throw BackupException(BackupError.corrupted);
      await _relinkPhotos(db, photos, placed);
    } finally {
      await db.close();
    }
  }

  /// Untuk tiap struk berfoto: foto dari backup ditulis ke folder struk
  /// (nama sama; kalau bentrok dengan file lain berisi beda → nama baru),
  /// foto yang tidak ikut tapi masih ada di HP dipakai lagi, sisanya
  /// `photo_path` = NULL supaya UI tidak menunjuk file hilang.
  Future<void> _relinkPhotos(AppDatabase db, List<BackupPhoto> photos, List<File> placed) async {
    final rows = await db
        .customSelect('SELECT id, photo_path FROM receipts WHERE photo_path IS NOT NULL')
        .get();
    if (rows.isEmpty) return;
    final dir = await _photos.directory();
    final byName = {for (final p in photos) p.name: p};
    final resolved = <String, String?>{};

    Future<String?> resolve(String name) async {
      if (!BackupPhotoBundle.isSafeName(name)) return null;
      var target = File(_join(dir.path, name));
      final photo = byName[name];
      if (photo == null) return await target.exists() ? target.path : null;
      if (await target.exists()) {
        if (_sameBytes(await target.readAsBytes(), photo.bytes)) return target.path;
        final dot = name.lastIndexOf('.');
        final stem = dot > 0 ? name.substring(0, dot) : name;
        final ext = dot > 0 ? name.substring(dot) : '';
        for (var n = 1; await target.exists(); n++) {
          target = File(_join(dir.path, '${stem}_r$n$ext'));
        }
      }
      final part = File('${target.path}.part');
      await part.writeAsBytes(photo.bytes, flush: true);
      await part.rename(target.path);
      placed.add(target);
      return target.path;
    }

    try {
      await db.transaction(() async {
        for (final row in rows) {
          final current = row.read<String>('photo_path');
          final name = photoFileName(current);
          final path = resolved.containsKey(name) ? resolved[name] : resolved[name] = await resolve(name);
          if (path == current) continue;
          await db.customUpdate('UPDATE receipts SET photo_path = ? WHERE id = ?',
              variables: [Variable<String>(path), Variable<int>(row.read<int>('id'))]);
        }
      });
    } on FileSystemException catch (e) {
      throw BackupException(BackupError.io, null, e);
    }
  }

  static bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _discard(List<File> placed) async {
    for (final f in placed) {
      await _deleteQuietly(f);
    }
    placed.clear();
  }

  /// Pulihkan = ganti semua: hapus file di folder struk yang tidak dirujuk
  /// DB baru (termasuk sisa `.part`). Gagal di sini tidak membatalkan
  /// pulihkan.
  Future<void> _sweepOrphanPhotos(AppDatabase db) async {
    try {
      final rows = await db.customSelect('SELECT photo_path FROM receipts WHERE photo_path IS NOT NULL').get();
      final keep = {for (final r in rows) r.read<String>('photo_path')};
      await _photos.sweepOrphans(keep, minAge: Duration.zero);
    } catch (e) {
      debugPrint('Bersihkan foto struk yatim gagal: $e');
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
      photoStore: ref.watch(receiptPhotoStoreProvider),
    ));
