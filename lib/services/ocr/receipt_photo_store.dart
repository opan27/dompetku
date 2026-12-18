// Penyimpanan foto struk di <app documents>/receipts/ (T-45 §6). Foto sudah
// dikompres image_picker (sisi terpanjang ≤ 1600 px, JPEG 75%) sebelum
// sampai sini; store ini hanya menyalin & menghapus. Tanpa jaringan.
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

class ReceiptPhotoStore {
  /// [documentsDir] & [clock] bisa diinjeksi di test (folder sementara).
  ReceiptPhotoStore({Future<Directory> Function()? documentsDir, DateTime Function()? clock})
      : _documentsDir = documentsDir ?? getApplicationDocumentsDirectory,
        _clock = clock ?? DateTime.now;

  final Future<Directory> Function() _documentsDir;
  final DateTime Function() _clock;

  static const folderName = 'receipts';

  /// Folder foto struk (dibuat kalau belum ada).
  Future<Directory> directory() async {
    final dir = Directory('${(await _documentsDir()).path}${Platform.pathSeparator}$folderName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Hapus seluruh folder foto struk (dipakai "Hapus semua data").
  Future<void> deleteAll() async {
    final dir = Directory('${(await _documentsDir()).path}${Platform.pathSeparator}$folderName');
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  String _join(Directory dir, String name) => '${dir.path}${Platform.pathSeparator}$name';

  /// File langsung di dalam [dir], tanpa ".." (path dari DB/backup tidak dipercaya).
  bool _isInside(Directory dir, String path) {
    String norm(String s) => s.replaceAll('\\', '/').replaceAll(RegExp('/+\$'), '');
    if (path.split(RegExp(r'[\\/]')).contains('..')) return false;
    return norm(File(path).absolute.parent.path) == norm(dir.absolute.path);
  }

  /// Salin [srcPath] ke folder struk sebagai `<timestamp>.jpg`; kembalikan
  /// path tujuan. File sumber tidak dihapus (urusan pemanggil).
  Future<String> save(String srcPath) async {
    final dir = await directory();
    final stamp = _clock().millisecondsSinceEpoch;
    var dest = _join(dir, '$stamp.jpg');
    for (var n = 1; await File(dest).exists(); n++) {
      dest = _join(dir, '${stamp}_$n.jpg');
    }
    await File(srcPath).copy(dest);
    return dest;
  }

  /// Hapus foto struk. Diam saja kalau [path] null/sudah hilang. Hanya file
  /// di dalam folder struk yang boleh dihapus (pengaman path dari DB/backup).
  Future<void> delete(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final dir = await directory();
      if (!_isInside(dir, path)) return;
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('Hapus foto struk gagal: $e');
    }
  }

  /// Nama file dari path foto (pemisah `/` atau `\\`). Path di DB/backup
  /// bisa beda awalan antar-perangkat, jadi foto dicocokkan per nama.
  static String fileNameOf(String path) =>
      path.split(RegExp(r'[\\/]')).lastWhere((s) => s.isNotEmpty, orElse: () => '');

  /// Hapus file di folder struk (termasuk sisa `.part`) yang namanya tidak
  /// ada di [referencedPaths] dan terakhir diubah ≥ [minAge] lalu. Batas umur
  /// melindungi foto hasil scan yang sedang di-Review (belum masuk DB);
  /// [Duration.zero] = hapus semua yatim. Folder tidak ada = tidak ada yang
  /// dihapus (folder tidak dibuat). Mengembalikan jumlah file terhapus;
  /// tidak pernah melempar.
  Future<int> sweepOrphans(Set<String> referencedPaths, {Duration minAge = const Duration(minutes: 10)}) async {
    var count = 0;
    try {
      final dir = Directory('${(await _documentsDir()).path}${Platform.pathSeparator}$folderName');
      if (!await dir.exists()) return 0;
      final keep = {for (final p in referencedPaths) fileNameOf(p)};
      final now = _clock();
      await for (final e in dir.list(followLinks: false)) {
        if (e is! File || keep.contains(fileNameOf(e.path))) continue;
        try {
          if (minAge > Duration.zero && now.difference(await e.lastModified()) < minAge) continue;
          await e.delete();
          count++;
        } on FileSystemException catch (err) {
          // File terkunci/hilang duluan: dicoba lagi di sapuan berikutnya.
          debugPrint('Hapus foto struk yatim gagal: $err');
        }
      }
    } catch (e) {
      debugPrint('Bersihkan foto struk yatim gagal: $e');
    }
    return count;
  }
}

/// Override di test dengan store berfolder sementara.
final receiptPhotoStoreProvider = Provider<ReceiptPhotoStore>((ref) => ReceiptPhotoStore());
