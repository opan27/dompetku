// Logika layar Tagihan rutin (PRD §6.11, §7 T-31): label tampilan, jatuh
// tempo terdekat, sakelar pengingat (minta izin notifikasi), dan aksi
// simpan/hapus/aktif lewat RecurringBillRepository.
import 'package:flutter/widgets.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/reminders/reminder_service.dart' show reminderServiceProvider;

// ─── Provider ────────────────────────────────────────────────────────────

/// Jumlah item "Jatuh tempo terdekat" yang ditampilkan.
const billsDueLimit = 3;

/// Sakelar "Pengingat tagihan" (default mati).
final billReminderOnProvider = Provider.autoDispose<bool>(
    (ref) => ref.watch(settingBoolProvider(SettingKeys.billReminderEnabled)).valueOrNull ?? false);

/// Sedang meminta izin notifikasi (sakelar dikunci sementara).
final billReminderBusyProvider = StateProvider.autoDispose<bool>((_) => false);

// ─── Tampilan ────────────────────────────────────────────────────────────

/// "tiap tgl 5".
String billDayLabel(int day) => 'tiap tgl $day';

/// "Rp 150.000 · tiap tgl 5".
String billSubLine(RecurringBillView v) => '${rupiah(v.bill.amount)} · ${billDayLabel(v.bill.dayOfMonth)}';

/// "Kos · BCA" (kategori boleh kosong).
String billMetaLine(RecurringBillView v) =>
    [if (v.category != null) v.category!.name, v.wallet.name].join(' · ');

/// Chip jatuh tempo: teks pendek + warna + kalimat pembaca layar.
typedef BillDueChip = ({String label, Color color, String spoken});

BillDueChip billDueChip(DateTime due, DateTime today) {
  final days = DateTime(due.year, due.month, due.day).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (days < 0) return (label: 'LEWAT ${-days} HARI', color: AppColors.pink, spoken: 'lewat ${-days} hari');
  if (days == 0) return (label: 'HARI INI', color: AppColors.peach, spoken: 'jatuh tempo hari ini');
  if (days == 1) return (label: 'BESOK', color: AppColors.peach, spoken: 'jatuh tempo besok');
  if (days <= 3) return (label: '$days HARI LAGI', color: AppColors.peach, spoken: 'jatuh tempo $days hari lagi');
  final fmt = due.year == today.year ? 'd MMM' : 'd MMM y';
  final label = DateFormat(fmt, 'id').format(due);
  return (
    label: label.toUpperCase(),
    color: AppColors.surface,
    spoken: 'jatuh tempo ${DateFormat('d MMMM y', 'id').format(due)}',
  );
}

/// Warna kotak ikon per jenis jatuh tempo.
Color dueKindColor(DueKind k) => switch (k) {
      DueKind.bill => AppColors.butter,
      DueKind.debt => AppColors.lilac,
      DueKind.paylater => AppColors.sky,
    };

// ─── Aksi ────────────────────────────────────────────────────────────────

/// Isian form tagihan. [id] null = tagihan baru.
class BillDraft {
  const BillDraft({
    this.id,
    required this.name,
    required this.amount,
    required this.walletId,
    required this.dayOfMonth,
    this.categoryId,
    this.active = true,
  });
  final int? id;
  final String name;
  final int amount;
  final int? walletId;
  final int dayOfMonth;
  final int? categoryId;
  final bool active;
}

final billsControllerProvider = Provider((ref) => BillsController(ref));

class BillsController {
  BillsController(this._ref);
  final Ref _ref;

  RecurringBillRepository get _repo => _ref.read(recurringBillRepositoryProvider);

  /// Simpan tagihan. Mengembalikan pesan error atau null kalau berhasil.
  Future<String?> save(BillDraft d) async {
    final walletId = d.walletId;
    if (walletId == null) return 'Pilih dompetnya dulu ya.';
    try {
      if (d.id == null) {
        await _repo.add(
          name: d.name,
          amount: d.amount,
          walletId: walletId,
          dayOfMonth: d.dayOfMonth,
          categoryId: d.categoryId,
        );
      } else {
        final old = await _repo.getById(d.id!);
        if (old == null) return 'Tagihannya sudah nggak ada.';
        await _repo.update(RecurringBill(
          id: old.id,
          name: d.name,
          amount: d.amount,
          categoryId: d.categoryId,
          walletId: walletId,
          dayOfMonth: d.dayOfMonth,
          active: old.active,
        ));
      }
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  Future<void> delete(int id) => _repo.delete(id);

  Future<void> setActive(int id, bool active) => _repo.setActive(id, active);

  /// Nyalakan/matikan pengingat. Menyalakan minta izin notifikasi dulu;
  /// ditolak → tetap mati. Mengembalikan pesan snackbar (null = diam).
  Future<String?> setReminder(bool on) async {
    final busy = _ref.read(billReminderBusyProvider.notifier);
    busy.state = true;
    try {
      final settings = _ref.read(settingsRepositoryProvider);
      if (!on) {
        await settings.setBool(SettingKeys.billReminderEnabled, false);
        return 'Pengingat tagihan dimatikan.';
      }
      final allowed = await _ref.read(reminderServiceProvider).requestPermission();
      if (!allowed) {
        await settings.setBool(SettingKeys.billReminderEnabled, false);
        return 'Yah, izin notifikasinya belum dikasih. Aktifkan di Pengaturan HP dulu ya.';
      }
      await settings.setBool(SettingKeys.billReminderEnabled, true);
      return 'Sip! Kamu bakal diingetin H-3 dan hari H.';
    } catch (_) {
      return 'Waduh, pengingatnya gagal diatur. Coba lagi ya.';
    } finally {
      if (busy.mounted) busy.state = false;
    }
  }
}
