// Cek keberadaan file foto struk sekali per path (async, di luar build()).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// true kalau file foto [path] masih ada. Path kosong = false. Hasil disimpan
/// selama layar yang memakainya masih terbuka.
final receiptPhotoExistsProvider = FutureProvider.autoDispose.family<bool, String>((ref, path) async {
  if (path.isEmpty) return false;
  try {
    return await File(path).exists();
  } on FileSystemException {
    return false;
  }
});

/// Nilai siap pakai dari [receiptPhotoExistsProvider]: false selama masih
/// dicek / tanpa foto.
bool watchReceiptPhotoExists(WidgetRef ref, String? path) =>
    path != null && path.isNotEmpty && (ref.watch(receiptPhotoExistsProvider(path)).valueOrNull ?? false);
