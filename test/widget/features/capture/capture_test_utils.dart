// Helper bersama test kartu "Catat transaksi ini?" (draft clipboard/share).
import 'dart:async';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/capture/capture_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// CaptureService palsu: test memancarkan id draft lewat [emit].
class FakeCaptureService implements CaptureService {
  final _drafts = StreamController<int>.broadcast();
  int clipboardChecks = 0;

  void emit(int id) => _drafts.add(id);

  @override
  Stream<int> get newDrafts => _drafts.stream;

  @override
  Future<int?> checkClipboard() async {
    clipboardChecks++;
    return null;
  }
}

/// Simpan draft pending dari [source] langsung lewat DB (tanpa sumber
/// notifikasi terdaftar), seperti yang dibuat CaptureService.
Future<int> insertCaptureDraft(
  ProviderContainer c, {
  String source = kClipboardSource,
  TxType type = TxType.expense,
  int amount = 25000,
  String? counterparty = 'KOPI KENANGAN',
  int? walletId,
  int? categoryId,
  DateTime? postedAt,
}) {
  final db = c.read(dbProvider);
  return db.into(db.notifDrafts).insert(NotifDraftsCompanion.insert(
        packageName: source,
        title: '',
        body: 'Pembayaran $amount ke $counterparty',
        postedAt: postedAt ?? DateTime(2026, 12, 8, 9),
        type: type,
        amount: amount,
        counterparty: Value(counterparty),
        walletId: Value(walletId),
        categoryId: Value(categoryId),
        dedupeKey: '$source-$amount-${postedAt ?? ''}-${DateTime.now().microsecondsSinceEpoch}',
      ));
}

/// Status draft [id] (dibaca langsung, tanpa stream).
Future<NotifDraftStatus> draftStatus(ProviderContainer c, int id) async {
  final db = c.read(dbProvider);
  final d = await (db.select(db.notifDrafts)..where((t) => t.id.equals(id))).getSingle();
  return d.status;
}

Future<List<Transaction>> allTransactions(ProviderContainer c) {
  final db = c.read(dbProvider);
  return db.select(db.transactions).get();
}
