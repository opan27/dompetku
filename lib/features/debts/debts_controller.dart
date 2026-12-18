// Logika layar Utang & piutang (PRD §6.10): pembagian daftar per tab,
// label tampilan (inisial, chip jatuh tempo, progress cicilan), pesan WA,
// dan aksi simpan/hapus/cicilan/lunas lewat DebtRepository.
import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart' show Color, StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/whatsapp_launcher.dart';

// ─── Provider ────────────────────────────────────────────────────────────

/// Daftar utang dibagi per arah: belum lunas & sudah lunas.
class DebtLists {
  DebtLists(List<DebtView> all) : _all = all;
  final List<DebtView> _all;

  List<DebtView> open(DebtDirection d) => [
        for (final v in _all)
          if (v.debt.direction == d && !v.isPaid) v,
      ];

  List<DebtView> paid(DebtDirection d) => [
        for (final v in _all)
          if (v.debt.direction == d && v.isPaid) v,
      ];
}

final debtListsProvider =
    Provider.autoDispose<AsyncValue<DebtLists>>((ref) => ref.watch(debtsProvider(null)).whenData(DebtLists.new));

/// Riwayat cicilan satu utang (autoDispose: tidak menumpuk per id).
final debtPaymentListProvider = StreamProvider.autoDispose.family<List<DebtPayment>, int>(
    (ref, debtId) => ref.watch(debtRepositoryProvider).watchPayments(debtId));

/// Satu utang (untuk sheet detail yang ikut berubah saat cicilan dicatat).
final debtViewProvider = StreamProvider.autoDispose.family<DebtView?, int>(
    (ref, id) => ref.watch(debtRepositoryProvider).watchDebt(id));

/// Tab aktif: Piutang (theyOweMe) / Utang (iOwe).
final debtsTabProvider = StateProvider.autoDispose<DebtDirection>((_) => DebtDirection.theyOweMe);

/// Bagian "Sudah lunas" sedang dibuka.
final debtsPaidOpenProvider = StateProvider.autoDispose<bool>((_) => false);

// ─── Tampilan ────────────────────────────────────────────────────────────

/// "Andi" → "AN", "Budi Santoso" → "BS".
String debtInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) return words.first.characters.take(2).toString().toUpperCase();
  return (words[0].characters.first + words[1].characters.first).toUpperCase();
}

/// Warna avatar pastel tetap per nama.
Color debtAvatarColor(String name) {
  final sum = name.trim().toLowerCase().codeUnits.fold<int>(0, (a, b) => a + b);
  return AppPalette.pastel[sum % AppPalette.pastel.length];
}

/// "15 Des 2026".
String debtDateLabel(DateTime d) => DateFormat('d MMM y', 'id').format(d.toLocal());

/// Chip jatuh tempo: teks pendek + warna + kalimat pembaca layar.
typedef DueChip = ({String label, Color color, String spoken});

/// Null kalau lunas atau tanpa tanggal. ≤ 3 hari → peach, lewat → pink.
DueChip? debtDueChip(DebtView v, DateTime today) {
  final days = v.daysUntilDue(today);
  if (days == null || v.isPaid) return null;
  if (days < 0) return (label: 'LEWAT ${-days} HARI', color: AppColors.pink, spoken: 'lewat ${-days} hari');
  if (days == 0) return (label: 'HARI INI', color: AppColors.peach, spoken: 'jatuh tempo hari ini');
  if (days == 1) return (label: 'BESOK', color: AppColors.peach, spoken: 'jatuh tempo besok');
  if (days <= 3) return (label: '$days HARI LAGI', color: AppColors.peach, spoken: 'jatuh tempo $days hari lagi');
  final due = v.debt.dueDate!.toLocal();
  final fmt = due.year == today.year ? 'd MMM' : 'd MMM y';
  final label = DateFormat(fmt, 'id').format(due);
  return (label: label.toUpperCase(), color: AppColors.surface, spoken: 'jatuh tempo ${debtDateLabel(due)}');
}

/// "Udah bayar Rp 50.000 dari Rp 200.000".
String debtPaidLine(DebtView v) {
  final who = v.debt.direction == DebtDirection.iOwe ? 'Kamu udah bayar' : 'Udah bayar';
  return '$who ${rupiah(v.debt.paid)} dari ${rupiah(v.debt.amount)}';
}

/// Pesan WA siap kirim, mis. "Halo Budi! Cuma ngingetin soal utang
/// Rp 150.000 (Patungan tiket, jatuh tempo 15 Des 2026). Makasih ya!".
String debtReminderText(DebtView v) {
  final d = v.debt;
  final extra = [
    if (d.note.trim().isNotEmpty) d.note.trim(),
    if (d.dueDate != null) 'jatuh tempo ${debtDateLabel(d.dueDate!)}',
  ];
  final detail = extra.isEmpty ? '' : ' (${extra.join(', ')})';
  return 'Halo ${d.person.trim()}! Cuma ngingetin soal utang ${rupiah(v.remaining)}$detail. Makasih ya!';
}

// ─── Aksi ────────────────────────────────────────────────────────────────

/// Isian form utang. [id] null = catatan baru.
class DebtDraft {
  const DebtDraft({
    this.id,
    required this.person,
    required this.direction,
    required this.amount,
    this.note = '',
    this.dueDate,
    this.walletId,
  });
  final int? id;
  final String person;
  final DebtDirection direction;
  final int amount;
  final String note;
  final DateTime? dueDate;

  /// Dompet sumber/tujuan uang pinjaman; null = tidak dari dompet (saldo
  /// tidak berubah).
  final int? walletId;
}

final debtsControllerProvider = Provider((ref) => DebtsController(ref));

class DebtsController {
  DebtsController(this._ref);
  final Ref _ref;

  DebtRepository get _repo => _ref.read(debtRepositoryProvider);

  /// Simpan utang. Mengembalikan pesan error atau null kalau berhasil.
  Future<String?> save(DebtDraft d) async {
    if (d.person.trim().length > AppSize.debtPersonMaxLength) {
      return 'Namanya kepanjangan, maksimal ${AppSize.debtPersonMaxLength} huruf.';
    }
    try {
      if (d.id == null) {
        await _repo.add(
            person: d.person,
            direction: d.direction,
            amount: d.amount,
            note: d.note,
            dueDate: d.dueDate,
            walletId: d.walletId,
            createdAt: _ref.read(clockProvider)());
      } else {
        await _repo.update(
            id: d.id!,
            person: d.person,
            direction: d.direction,
            amount: d.amount,
            note: d.note,
            dueDate: d.dueDate,
            walletId: Value(d.walletId));
      }
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  /// Hapus utang. Mengembalikan pesan error atau null kalau berhasil
  /// (mis. piutang dari struk → [ReceiptLinkedException]).
  Future<String?> delete(int id) async {
    try {
      await _repo.delete(id);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  /// Catat cicilan. Mengembalikan pesan error atau null kalau berhasil.
  Future<String?> addPayment(int debtId, int amount, {int? walletId}) async {
    try {
      await _repo.addPayment(debtId, amount, date: _ref.read(clockProvider)(), walletId: walletId);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  /// Tandai lunas (dompet = dompet utangnya kalau masih aktif). Mengembalikan
  /// id cicilan pelunasan (buat Urungkan).
  Future<int?> markPaid(int debtId) => _repo.markPaid(debtId, date: _ref.read(clockProvider)());

  /// Hapus satu cicilan (juga dipakai untuk mengurungkan "Lunas").
  Future<void> deletePayment(int paymentId) => _repo.deletePayment(paymentId);

  /// Kembalikan cicilan yang barusan dihapus persis (dompet ikut). `false`
  /// kalau gagal.
  Future<bool> restorePayment(DebtPayment p) async {
    try {
      await _repo.restorePayment(p);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Buka WhatsApp dengan pesan pengingat. `false` kalau WA nggak ketemu.
  Future<bool> remind(DebtView v) => _ref.read(whatsAppLauncherProvider).send(debtReminderText(v));
}
