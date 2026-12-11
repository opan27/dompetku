// File sementara milik app di folder cache (export, backup, rekaman
// notifikasi, salinan share/file picker). Isinya data keuangan, jadi
// dihapus setelah dibagikan dan disapu saat app dibuka (cadangan kalau app
// mati sebelum sempat menghapus) serta saat "Hapus semua data".
// File yang disimpan user ke lokasi pilihannya (Drive, Files, WA) tidak
// pernah disentuh: yang dihapus hanya entri di folder cache app.
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Nama entri di folder cache yang boleh disapu.
/// - `dompetku_*` / `dompetku-*`: export, rekaman `.txt`, folder kerja backup.
/// - `share_plus`: salinan file yang dibagikan (Android menyalin ke sini).
/// - `file_picker`: salinan file backup yang dipilih untuk dipulihkan.
@visibleForTesting
bool isAppTempName(String name) =>
    name.startsWith('dompetku_') || name.startsWith('dompetku-') || name == 'share_plus' || name == 'file_picker';

/// Hapus [path] tanpa melempar error (file/folder sudah hilang = beres).
Future<void> deleteTempQuietly(String path) async {
  try {
    final type = await FileSystemEntity.type(path);
    if (type == FileSystemEntityType.notFound) return;
    await (type == FileSystemEntityType.directory ? Directory(path) : File(path)).delete(recursive: true);
  } catch (e) {
    debugPrint('Hapus file sementara gagal: $e');
  }
}

class TempFiles {
  TempFiles({Future<Directory> Function()? tempDir, Future<Directory> Function()? documentsDir})
      : _tempDir = tempDir ?? getTemporaryDirectory,
        _documentsDir = documentsDir ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _tempDir;
  final Future<Directory> Function() _documentsDir;
  final _held = <String>{};

  /// Jangan sapu [path] dulu (mis. gambar Share yang masih menunggu dibaca
  /// setelah buka kunci). Lepas dengan [release] / [delete].
  /// Dicocokkan per nama file (path native & Dart bisa beda awalan).
  void hold(String path) => _held.add(_nameOf(path));

  void release(String path) => _held.remove(_nameOf(path));

  /// Lepas semua tahanan (untuk "Hapus semua data").
  void releaseAll() => _held.clear();

  static String _nameOf(String path) => path.split(RegExp(r'[/\\]')).lastWhere((s) => s.isNotEmpty, orElse: () => path);

  /// Hapus satu file sementara (setelah dibagikan). Tidak pernah melempar.
  Future<void> delete(String path) {
    release(path);
    return deleteTempQuietly(path);
  }

  /// Sapu semua entri milik app di folder cache. Mengembalikan jumlah entri
  /// yang dihapus. Tidak pernah melempar.
  Future<int> sweep() async {
    var count = 0;
    try {
      final dir = await _tempDir();
      if (!await dir.exists()) return 0;
      await for (final e in dir.list(followLinks: false)) {
        final name = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => '');
        if (!isAppTempName(name) || _held.contains(name)) continue;
        await deleteTempQuietly(e.path);
        count++;
      }
    } catch (e) {
      debugPrint('Sapu file sementara gagal: $e');
    }
    return count;
  }

  /// Sisa salinan DB lama dari pulihkan backup yang terputus
  /// (`dompetku.sqlite.pre-restore*`, `*.restore-tmp`) di folder dokumen.
  Future<void> deleteRestoreLeftovers() async {
    try {
      final dir = await _documentsDir();
      if (!await dir.exists()) return;
      await for (final e in dir.list(followLinks: false)) {
        final name = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => '');
        if (name.startsWith('dompetku.sqlite.pre-restore') || name.startsWith('dompetku.sqlite.restore-tmp')) {
          await deleteTempQuietly(e.path);
        }
      }
    } catch (e) {
      debugPrint('Hapus sisa pulihkan gagal: $e');
    }
  }
}

/// Override di test dengan folder sementara sendiri.
final tempFilesProvider = Provider<TempFiles>((_) => TempFiles());
