// Sapu foto struk yatim saat app dibuka (QA Q45-4b). File di
// <documents>/receipts/ bisa tertinggal kalau app mati di jendela undo
// setelah hapus struk, atau layar ditutup saat OCR. Tanpa jaringan.
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import 'receipt_photo_store.dart';

class ReceiptPhotoSweeper {
  ReceiptPhotoSweeper(this._db, this._store);

  final AppDatabase _db;
  final ReceiptPhotoStore _store;

  /// Baca path foto yang masih dirujuk DB (query baca ringan), lalu hapus
  /// file yatim yang lebih tua dari [minAge]. Mengembalikan jumlah file
  /// terhapus; tidak pernah melempar.
  Future<int> run({Duration minAge = const Duration(minutes: 10)}) async {
    try {
      final rows = await _db.customSelect('SELECT photo_path FROM receipts WHERE photo_path IS NOT NULL').get();
      final referenced = {for (final r in rows) r.read<String>('photo_path')};
      return await _store.sweepOrphans(referenced, minAge: minAge);
    } catch (e) {
      debugPrint('Sapu foto struk yatim saat start gagal: $e');
      return 0;
    }
  }
}

/// Override di widget test supaya tidak menyentuh path_provider.
final receiptPhotoSweeperProvider = Provider<ReceiptPhotoSweeper>(
  (ref) => ReceiptPhotoSweeper(ref.read(dbProvider), ref.read(receiptPhotoStoreProvider)),
);
