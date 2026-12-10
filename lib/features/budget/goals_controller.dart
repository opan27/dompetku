// Logika tab Target (PRD §6.9): label tenggat & nominal, kalimat Dompi,
// simpan/hapus target, "+ Tabung" (opsional potong saldo → Celengan).
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart' show DompiMood;
import '../../data/budget_providers.dart';
import 'budget_controller.dart' show DompiTalk;

// ─── Tampilan ────────────────────────────────────────────────────────────

/// Warna kartu target ke-[index] (bergiliran).
Color goalCardColor(int index) => AppPalette.goalCards[index % AppPalette.goalCards.length];

/// "Rp 3.200.000 / Rp 5.000.000".
String goalAmountLine(GoalProgress g) => '${rupiah(g.saved)} / ${rupiah(g.target)}';

/// Tanggal tenggat singkat, mis. "Mar 2027".
String goalDateLabel(DateTime d) => DateFormat('d MMM y', 'id').format(d.toLocal());

/// Tenggat + sisa hari, mis. "12 Mar 2027 · 94 hari lagi".
String goalDeadlineLabel(GoalProgress g, DateTime today) {
  final deadline = g.deadline;
  if (g.isCompleted) return 'Target tercapai!';
  if (deadline == null) return 'Tanpa tenggat';
  final date = goalDateLabel(deadline);
  final d = g.daysLeft(today)!;
  if (d < 0) return '$date · lewat ${-d} hari';
  if (d == 0) return '$date · hari ini!';
  return '$date · $d hari lagi';
}

/// Balon Dompi tab Target: rayakan target 100% (PRD §6.9).
DompiTalk goalsTalk(GoalsOverview o) {
  if (o.anyCompleted) {
    final done = o.completed;
    final more = done.length > 1 ? ' (+${done.length - 1} lagi)' : '';
    return DompiTalk(
      mood: DompiMood.celebrate,
      text: 'Yeay! Target ${done.first.name}$more udah tercapai!',
      color: AppColors.yellow,
    );
  }
  final closest = o.closest;
  if (closest == null) {
    return const DompiTalk(
      mood: DompiMood.happy,
      text: 'Mau nabung buat apa? Bikin target pertamamu yuk!',
      color: AppColors.mint,
    );
  }
  return DompiTalk(
    mood: DompiMood.happy,
    text: '${closest.name} tinggal ${100 - closest.rawPercent}% lagi. Gas terus!',
    color: AppColors.mint,
  );
}

// ─── Aksi ────────────────────────────────────────────────────────────────

/// Isian form target. [id] null = target baru.
class GoalDraft {
  const GoalDraft({this.id, required this.name, required this.target, this.deadline});
  final int? id;
  final String name;
  final int target;
  final DateTime? deadline;
}

final goalsControllerProvider = Provider((ref) => GoalsController(ref));

class GoalsController {
  GoalsController(this._ref);
  final Ref _ref;

  GoalRepository get _repo => _ref.read(goalRepositoryProvider);

  /// Simpan target. Mengembalikan pesan error atau null kalau berhasil.
  Future<String?> save(GoalDraft d) async {
    if (d.name.trim().length > AppSize.goalNameMaxLength) {
      return 'Nama kepanjangan, maksimal ${AppSize.goalNameMaxLength} huruf.';
    }
    try {
      if (d.id == null) {
        await _repo.add(name: d.name, target: d.target, deadline: d.deadline);
      } else {
        await _repo.update(id: d.id!, name: d.name, target: d.target, deadline: d.deadline);
      }
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  Future<void> delete(int id) => _repo.delete(id);

  /// "+ Tabung". [fromWalletId] diisi = potong saldo dompet itu (transfer ke
  /// Celengan). Mengembalikan pesan error atau null kalau berhasil.
  Future<String?> deposit({required int goalId, required int amount, required bool cut, int? fromWalletId}) async {
    if (cut && fromWalletId == null) return 'Pilih dompet asalnya dulu ya.';
    try {
      await _repo.addDeposit(goalId, amount, fromWalletId: cut ? fromWalletId : null);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }
}
