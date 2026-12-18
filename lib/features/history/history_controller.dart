// Logika Riwayat (PRD §6.7): cari, chip filter, filter dompet (dari kartu
// Dompet), lazy load per halaman, hapus geser + Urungkan.
// Widget Riwayat hanya membaca provider di file ini & provider data-layer.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../home/home_controller.dart' show HomeTxItem, homeTxItemOf;

/// Jumlah baris per halaman lazy load.
const historyPageSize = 50;

/// Chip filter Riwayat.
enum HistoryChip {
  all('Semua'),
  expense('Keluar'),
  income('Masuk'),
  auto('Auto');

  const HistoryChip(this.label);
  final String label;
}

@immutable
class HistoryState {
  const HistoryState({
    this.query = '',
    this.chip = HistoryChip.all,
    this.walletId,
    this.limit = historyPageSize,
    this.removed = const {},
  });

  final String query;
  final HistoryChip chip;

  /// Hanya transaksi dompet ini (asal/tujuan); null = semua dompet.
  final int? walletId;

  /// Banyak baris yang sudah dimuat (naik [historyPageSize] tiap halaman).
  final int limit;

  /// Id yang baru digeser-hapus: langsung disembunyikan supaya [Dismissible]
  /// tidak menunggu stream DB.
  final Set<int> removed;

  TxFilter get filter => TxFilter(
        query: query.trim(),
        type: switch (chip) {
          HistoryChip.expense => TxType.expense,
          HistoryChip.income => TxType.income,
          _ => null,
        },
        source: chip == HistoryChip.auto ? TxSource.auto : null,
        walletId: walletId,
        limit: limit,
      );

  HistoryState copyWith({String? query, HistoryChip? chip, Object? walletId = _keep, int? limit, Set<int>? removed}) =>
      HistoryState(
        query: query ?? this.query,
        chip: chip ?? this.chip,
        walletId: identical(walletId, _keep) ? this.walletId : walletId as int?,
        limit: limit ?? this.limit,
        removed: removed ?? this.removed,
      );
}

const _keep = Object();

/// Kunci family = dompet awal dari URL `/history?wallet=<id>` (null = semua).
final historyControllerProvider =
    NotifierProvider.autoDispose.family<HistoryController, HistoryState, int?>(HistoryController.new);

class HistoryController extends AutoDisposeFamilyNotifier<HistoryState, int?> {
  @override
  HistoryState build(int? arg) => HistoryState(walletId: arg);

  /// Ganti kata kunci; halaman kembali ke awal.
  void setQuery(String q) {
    if (q == state.query) return;
    state = state.copyWith(query: q, limit: historyPageSize);
  }

  void setChip(HistoryChip chip) {
    if (chip == state.chip) return;
    state = state.copyWith(chip: chip, limit: historyPageSize);
  }

  /// Lepas filter dompet.
  void clearWallet() => state = state.copyWith(walletId: null, limit: historyPageSize);

  /// Muat halaman berikutnya (dipanggil saat gulir dekat bawah & masih ada
  /// sisa). [loaded] = baris yang sudah diterima; selama halaman sebelumnya
  /// belum datang, panggilan berikutnya diabaikan.
  void loadMore(int loaded) {
    if (loaded < state.limit) return;
    state = state.copyWith(limit: state.limit + historyPageSize);
  }

  TransactionRepository get _repo => ref.read(transactionRepositoryProvider);

  /// Hapus (geser). Mengembalikan transaksi terhapus untuk [undo]; null kalau
  /// sudah tidak ada.
  Future<Transaction?> delete(int id) async {
    state = state.copyWith(removed: {...state.removed, id});
    try {
      final deleted = await _repo.delete(id);
      if (deleted == null) _unhide(id);
      return deleted;
    } catch (_) {
      _unhide(id);
      rethrow;
    }
  }

  /// Kembalikan transaksi yang barusan dihapus. false = gagal dipulihkan
  /// (baris tetap tersembunyi karena memang sudah terhapus); tidak melempar.
  Future<bool> undo(Transaction tx) async {
    try {
      await _repo.restore(tx);
    } catch (_) {
      return false;
    }
    _unhide(tx.id);
    return true;
  }

  void _unhide(int id) {
    if (!state.removed.contains(id)) return;
    state = state.copyWith(removed: {...state.removed}..remove(id));
  }
}

// ─── Tampilan ────────────────────────────────────────────────────────────

/// Satu baris Riwayat (siap tampil): transaksi atau mutasi utang.
sealed class HistoryItem {
  const HistoryItem();
}

class HistoryTxItem extends HistoryItem {
  const HistoryTxItem(this.tx);
  final HomeTxItem tx;
}

/// Mutasi saldo dari utang/piutang ber-dompet: baris netral, bukan
/// pemasukan/pengeluaran, tidak bisa digeser-hapus. Tap → struk asal
/// (piutang split) atau layar Utang.
class HistoryMovementItem extends HistoryItem {
  const HistoryMovementItem({
    required this.key,
    required this.title,
    required this.meta,
    required this.amount,
    required this.inflow,
    this.receiptId,
  });

  /// `debt:<id>` / `payment:<id>`.
  final String key;

  /// "Dipinjamkan ke Andi", "Andi bayar", dst.
  final String title;

  /// "BCA · 12.10".
  final String meta;

  /// Rupiah positif; arah lihat [inflow].
  final int amount;
  final bool inflow;
  final int? receiptId;
}

/// [untimed] = id struk tanpa jam: jamnya tidak ditampilkan.
HistoryMovementItem historyMovementItemOf(DebtMovementView m, {Set<int> untimed = const {}}) => HistoryMovementItem(
      key: m.key,
      title: m.label,
      meta: untimed.contains(m.receiptId) && m.paymentId == null
          ? m.wallet.name
          : '${m.wallet.name} · ${historyTime(m.date)}',
      amount: m.amount,
      inflow: m.isInflow,
      receiptId: m.receiptId,
    );

/// Satu hari di Riwayat (siap tampil).
class HistoryDay {
  const HistoryDay({required this.day, required this.label, required this.net, required this.items});

  final DateTime day;

  /// "Hari ini · Sel 8 Des", "Kemarin · Sen 7 Des", "Sabtu 5 Des", "Rabu 3 Des 2025".
  final String label;

  /// Pemasukan − pengeluaran hari itu (transfer & mutasi utang tidak dihitung).
  final int net;
  final List<HistoryItem> items;
}

/// Label grup hari.
String historyDayLabel(DateTime day, DateTime today) {
  final d = DateTime.utc(day.year, day.month, day.day);
  final diff = DateTime.utc(today.year, today.month, today.day).difference(d).inDays;
  final short = DateFormat('EEE d MMM', 'id').format(day);
  if (diff == 0) return 'Hari ini · $short';
  if (diff == 1) return 'Kemarin · $short';
  final pattern = day.year == today.year ? 'EEEE d MMM' : 'EEEE d MMM y';
  return DateFormat(pattern, 'id').format(day);
}

/// Jam transaksi untuk meta baris: "12.10".
String historyTime(DateTime date) => DateFormat('HH.mm', 'id').format(date.toLocal());

/// Transaksi terfilter (realtime). Saat filter/halaman berubah, nilai lama
/// tetap tersedia lewat `valueOrNull` selama memuat.
final historyRawProvider = StreamProvider.autoDispose.family<List<TxView>, int?>((ref, arg) {
  final filter = ref.watch(historyControllerProvider(arg).select((s) => s.filter));
  return ref.watch(transactionRepositoryProvider).watchTransactions(filter);
});

final historyCountProvider = StreamProvider.autoDispose.family<int, int?>((ref, arg) {
  final filter = ref.watch(historyControllerProvider(arg).select((s) => s.filter.copyWith(limit: 0, offset: 0)));
  return ref.watch(transactionRepositoryProvider).watchCount(filter);
});

/// Masih ada transaksi yang belum dimuat?
final historyHasMoreProvider = Provider.autoDispose.family<bool, int?>((ref, arg) {
  final limit = ref.watch(historyControllerProvider(arg).select((s) => s.limit));
  final count = ref.watch(historyCountProvider(arg)).valueOrNull ?? 0;
  return count > limit;
});

/// Id struk tanpa jam (receipts.has_time false): jamnya disembunyikan.
final historyUntimedReceiptsProvider = StreamProvider.autoDispose<Set<int>>(
    (ref) => ref.watch(receiptRepositoryProvider).watchUntimedReceiptIds());

/// Mutasi utang/piutang ber-dompet yang cocok dengan filter Riwayat
/// (kosong kalau chip/jenis filter tidak mungkin memuatnya, mis. "Keluar").
final historyMovementsProvider = StreamProvider.autoDispose.family<List<DebtMovementView>, int?>((ref, arg) {
  final filter = ref.watch(historyControllerProvider(arg).select((s) => DebtMovementFilter.fromTxFilter(s.filter)));
  if (filter == null) return Stream.value(const []);
  return ref.watch(debtRepositoryProvider).watchMovements(filter);
});

/// Grup per hari (transaksi + mutasi utang), tanpa baris yang baru
/// digeser-hapus.
final historyDaysProvider = Provider.autoDispose.family<AsyncValue<List<HistoryDay>>, int?>((ref, arg) {
  final removed = ref.watch(historyControllerProvider(arg).select((s) => s.removed));
  final today = ref.watch(todayProvider);
  // Selama jumlah transaksi belum terbaca, anggap masih ada halaman lagi:
  // mutasi lama ditahan dulu supaya tidak muncul lalu hilang.
  final countKnown = ref.watch(historyCountProvider(arg)).hasValue;
  final hasMore = !countKnown || ref.watch(historyHasMoreProvider(arg));
  final untimed = ref.watch(historyUntimedReceiptsProvider).valueOrNull ?? const <int>{};
  final moves = ref.watch(historyMovementsProvider(arg)).valueOrNull ?? const <DebtMovementView>[];
  return ref.watch(historyRawProvider(arg)).whenData((list) {
    final txs = [for (final v in list) if (!removed.contains(v.tx.id)) v];
    return [
      for (final g in groupHistoryByDay(mergeHistory(txs, moves, hasMoreTx: hasMore)))
        HistoryDay(
          day: g.day,
          label: historyDayLabel(g.day, today),
          net: g.net,
          items: [
            for (final e in g.entries)
              switch (e) {
                TxHistoryEntry(:final tx) => HistoryTxItem(homeTxItemOf(tx, today,
                    when: untimed.contains(tx.tx.receiptId) ? (_) => '' : historyTime)),
                DebtMovementHistoryEntry(:final movement) => historyMovementItemOf(movement, untimed: untimed),
              },
          ],
        ),
    ];
  });
});

/// Nama dompet yang sedang jadi filter (termasuk yang diarsipkan); null kalau tidak ada.
final historyWalletNameProvider = Provider.autoDispose.family<String?, int?>((ref, arg) {
  final id = ref.watch(historyControllerProvider(arg).select((s) => s.walletId));
  if (id == null) return null;
  final all = ref.watch(allWalletsProvider).valueOrNull ?? const <WalletWithBalance>[];
  for (final w in all) {
    if (w.id == id) return w.name;
  }
  return null;
});

/// Belum ada transaksi sama sekali (bukan karena filter/cari)?
final historyEmptyAllProvider = StreamProvider.autoDispose<bool>((ref) =>
    ref.watch(transactionRepositoryProvider).watchCount(const TxFilter(limit: 0)).map((n) => n == 0));
