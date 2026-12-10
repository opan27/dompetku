// Logika layar Export (PRD §6.11, §7, T-35): rentang tanggal (bulan ini /
// bulan lalu / pilih tanggal), format CSV/Excel/PDF, jumlah transaksi di
// rentang, dan export → share sheet lewat ExportService.
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/export/export_service.dart';

enum ExportPreset { thisMonth, lastMonth, custom }

enum ExportFormat { csv, excel, pdf }

/// Pilihan di layar. [from]/[to] tanggal lokal jam 00.00, inklusif.
class ExportSelection {
  const ExportSelection({required this.preset, required this.from, required this.to, this.format = ExportFormat.csv});

  final ExportPreset preset;
  final DateTime from;
  final DateTime to;
  final ExportFormat format;

  /// Filter transaksi rentang ini: [from, to + 1 hari).
  TxFilter get filter =>
      TxFilter(from: from, to: DateTime(to.year, to.month, to.day + 1), limit: exportMaxRows);

  ExportSelection copyWith({ExportPreset? preset, DateTime? from, DateTime? to, ExportFormat? format}) =>
      ExportSelection(
        preset: preset ?? this.preset,
        from: from ?? this.from,
        to: to ?? this.to,
        format: format ?? this.format,
      );
}

/// Batas baris sekali export (praktis "semua").
const exportMaxRows = 0x7fffffff;

/// Rentang bulan kalender yang memuat [day].
(DateTime, DateTime) monthRange(DateTime day) =>
    (DateTime(day.year, day.month), DateTime(day.year, day.month + 1, 0));

/// "1 Des 2026 – 31 Des 2026" (tahun sama → "1 – 31 Des 2026" tidak dipakai
/// supaya jelas dibaca).
String exportRangeLabel(DateTime from, DateTime to) {
  final f = DateFormat('d MMM y', 'id');
  return from == to ? f.format(from) : '${f.format(from)} – ${f.format(to)}';
}

/// Baris export dari satu transaksi.
ExportRow exportRowOf(TxView v) {
  final t = v.tx;
  return ExportRow(
    date: t.date.toLocal(),
    type: switch (t.type) {
      TxType.expense => ExportType.expense,
      TxType.income => ExportType.income,
      TxType.transfer => ExportType.transfer,
    },
    category: t.type == TxType.transfer ? '' : (v.category?.name ?? ''),
    wallet: v.wallet.name,
    toWallet: t.type == TxType.transfer ? v.toWallet?.name : null,
    amount: t.amount,
    note: t.note,
    source: switch (t.source) {
      TxSource.manual => 'manual',
      TxSource.auto => 'AUTO',
      TxSource.ocr => 'OCR',
    },
  );
}

class ExportController extends AutoDisposeNotifier<ExportSelection> {
  @override
  ExportSelection build() {
    final (from, to) = monthRange(ref.read(todayProvider));
    return ExportSelection(preset: ExportPreset.thisMonth, from: from, to: to);
  }

  void setPreset(ExportPreset p) {
    final today = ref.read(todayProvider);
    final (from, to) = switch (p) {
      ExportPreset.lastMonth => monthRange(DateTime(today.year, today.month - 1)),
      _ => monthRange(today),
    };
    state = state.copyWith(preset: p, from: from, to: to);
  }

  /// Rentang pilihan sendiri (dari date range picker).
  void setRange(DateTime from, DateTime to) => state = state.copyWith(
        preset: ExportPreset.custom,
        from: DateTime(from.year, from.month, from.day),
        to: DateTime(to.year, to.month, to.day),
      );

  void setFormat(ExportFormat f) => state = state.copyWith(format: f);

  /// Ambil transaksi, buat file, buka share sheet. Mengembalikan pesan
  /// snackbar (null = share sheet ditutup tanpa pesan).
  Future<String?> export() async {
    final s = state;
    try {
      final txs = await ref.read(transactionRepositoryProvider).getTransactions(s.filter);
      if (txs.isEmpty) return 'Belum ada transaksi di rentang ini.';
      // Urut lama → baru supaya enak dibaca di file.
      final rows = [for (final v in txs.reversed) exportRowOf(v)];
      final req = ExportRequest(from: s.from, to: s.to, rows: rows);
      final service = ref.read(exportServiceProvider);
      final file = switch (s.format) {
        ExportFormat.csv => await service.toCsv(req),
        ExportFormat.excel => await service.toExcel(req),
        ExportFormat.pdf => await service.toPdf(req),
      };
      final outcome = await service.share(file);
      return outcome == ShareOutcome.dismissed ? null : 'File export siap! ${rows.length} transaksi.';
    } catch (e) {
      debugPrint('Export gagal: $e');
      return 'Waduh, export-nya gagal. Coba lagi ya.';
    }
  }
}

final exportControllerProvider =
    NotifierProvider.autoDispose<ExportController, ExportSelection>(ExportController.new);

/// Jumlah transaksi di rentang terpilih (realtime).
final exportCountProvider = StreamProvider.autoDispose<int>((ref) {
  final filter = ref.watch(exportControllerProvider.select((s) => s.filter));
  return ref.watch(transactionRepositoryProvider).watchCount(filter);
});

/// Sedang membuat file.
final exportBusyProvider = StateProvider.autoDispose<bool>((_) => false);
