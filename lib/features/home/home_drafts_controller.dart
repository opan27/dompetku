// Logika kartu konfirmasi catat otomatis & lonceng notifikasi Beranda
// (PRD §6.3, §7.1): teks kartu draft, item jatuh tempo dekat, jumlah badge,
// dan aksi Simpan / Ubah / Abaikan lewat NotifRepository.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/count_up_rupiah.dart' show hiddenRupiah;
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/capture/capture_service.dart' show kClipboardSource, kShareSource;
import 'home_controller.dart' show shortWhen;

// ─── Teks kartu draft ────────────────────────────────────────────────────

/// "Pemasukan Rp 150.000 dari GOOGLE IRELAND LTD" / "Pengeluaran Rp 25.000
/// ke KOPI KENANGAN". [hidden] = nominal disamarkan.
String draftHeadline(NotifDraftView v, {required bool hidden}) {
  final d = v.draft;
  final income = d.type == TxType.income;
  final money = hidden ? hiddenRupiah : rupiah(d.amount);
  final cp = d.counterparty?.trim();
  final who = cp == null || cp.isEmpty ? '' : ' ${income ? 'dari' : 'ke'} $cp';
  return '${income ? 'Pemasukan' : 'Pengeluaran'} $money$who';
}

/// Asal draft: notifikasi aplikasi, teks yang disalin, atau Share Sheet.
enum DraftOrigin { notif, clipboard, share }

DraftOrigin draftOrigin(NotifDraftView v) => switch (v.draft.packageName) {
      kClipboardSource => DraftOrigin.clipboard,
      kShareSource => DraftOrigin.share,
      _ => DraftOrigin.notif,
    };

/// Label sumber di kartu draft (bukan nama paket mentah).
String draftSourceLabel(NotifDraftView v) => switch (draftOrigin(v)) {
      DraftOrigin.clipboard => 'Dari clipboard',
      DraftOrigin.share => 'Dari Share',
      DraftOrigin.notif => 'Dari notifikasi',
    };

/// Pesan setelah draft diabaikan.
String draftDismissedMessage(NotifDraftView v) =>
    draftOrigin(v) == DraftOrigin.notif ? 'Oke, notifikasi ini diabaikan.' : 'Oke, transaksi ini nggak dicatat.';

/// Tebakan kategori: "Gaji?" atau ajakan memilih.
String draftCategoryLabel(NotifDraftView v) => v.category == null ? 'Pilih kategori' : '${v.category!.name}?';

/// "SeaBank · 09.00" atau "Dompet belum dipilih · kemarin".
String draftMeta(NotifDraftView v, DateTime today) =>
    '${v.wallet?.name ?? 'Dompet belum dipilih'} · ${shortWhen(v.draft.postedAt, today)}';

/// Simpan 1 ketukan hanya kalau kategori & dompet sudah ada; selain itu
/// tombol Simpan membuka sheet Ubah. [walletId] = dompet yang dipilih di
/// kartu (draft tanpa dompet, mis. dari clipboard).
bool draftReady(NotifDraftView v, {int? walletId}) => v.category != null && (walletId ?? v.wallet?.id) != null;

// ─── Jatuh tempo dekat & badge ───────────────────────────────────────────

/// Selisih hari [due] dari [today] (minus = sudah lewat).
int daysUntil(DateTime due, DateTime today) =>
    DateTime.utc(due.year, due.month, due.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

/// "Hari ini", "Besok", "3 hari lagi", "Lewat 2 hari".
String dueWhenLabel(DateTime due, DateTime today) {
  final d = daysUntil(due, today);
  if (d == 0) return 'Hari ini';
  if (d == 1) return 'Besok';
  if (d > 1) return '$d hari lagi';
  return 'Lewat ${-d} hari';
}

/// Item jatuh tempo ≤ [AppSize.dueSoonDays] hari lagi (termasuk yang lewat).
final homeDueSoonProvider = Provider<List<DueSource>>((ref) {
  final today = ref.watch(todayProvider);
  final items = ref.watch(dueItemsProvider).valueOrNull ?? const <DueSource>[];
  return [
    for (final i in items)
      if (daysUntil(i.dueDate, today) <= AppSize.dueSoonDays) i
  ];
});

/// Angka badge lonceng = draft menunggu + jatuh tempo dekat.
final homeNotifCountProvider = Provider<int>(
    (ref) => (ref.watch(pendingNotifDraftCountProvider).valueOrNull ?? 0) + ref.watch(homeDueSoonProvider).length);

// ─── Aksi ────────────────────────────────────────────────────────────────

final homeDraftActionsProvider = Provider((ref) => HomeDraftActions(ref));

class HomeDraftActions {
  HomeDraftActions(this._ref);
  final Ref _ref;

  NotifRepository get _repo => _ref.read(notifRepositoryProvider);

  /// Simpan draft jadi transaksi `auto`; nilai opsional dari sheet Ubah.
  /// Mengembalikan pesan error (Bahasa Indonesia) atau null kalau berhasil.
  Future<String?> confirm(int id, {int? amount, int? categoryId, int? walletId, TxType? type}) async {
    try {
      await _repo.confirmDraft(id, amount: amount, categoryId: categoryId, walletId: walletId, type: type);
      return null;
    } on DataException catch (e) {
      return e.message;
    } catch (_) {
      return 'Waduh, gagal nyimpen. Coba lagi ya.';
    }
  }

  /// Abaikan draft (tidak bisa dibatalkan; notifikasi yang sama tidak
  /// muncul lagi). Mengembalikan pesan error atau null.
  Future<String?> dismiss(int id) async {
    try {
      await _repo.dismissDraft(id);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }
}
