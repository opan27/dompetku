// Logika Beranda (PRD §6.3): view model turunan provider data-layer +
// aksi tombol mata. Widget Beranda hanya membaca provider di file ini
// dan provider data-layer, tanpa query sendiri.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

/// Jumlah transaksi terakhir di Beranda.
const homeRecentLimit = 5;

// ─── Aksi ────────────────────────────────────────────────────────────────

final homeControllerProvider = Provider((ref) => HomeController(ref));

class HomeController {
  HomeController(this._ref);
  final Ref _ref;

  /// Simpan pilihan sembunyikan saldo di settings (bertahan setelah app ditutup).
  Future<void> setHideBalance(bool hide) =>
      _ref.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, hide);
}

/// Saldo disembunyikan? Selama setting belum terbaca dianggap `true`
/// supaya nominal tidak sempat "berkedip" tampil.
final homeHiddenProvider = Provider<bool>((ref) => ref.watch(hideBalanceProvider).valueOrNull ?? true);

/// Label periode budget berjalan di kartu saldo, mis. "Periode 1 Des –
/// 30 Des"; null selama periode belum terbaca.
final homePeriodLabelProvider = Provider<String?>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(currentPeriodProvider).valueOrNull?.labelFor(today);
});

// ─── Sapaan ──────────────────────────────────────────────────────────────

String? _clean(String? nickname) {
  final n = nickname?.trim();
  return (n == null || n.isEmpty) ? null : n;
}

/// "Hai, Taufan!" atau "Hai, kamu!" kalau belum ada nama panggilan.
String greetingOf(String? nickname) => 'Hai, ${_clean(nickname) ?? 'kamu'}!';

/// Inisial avatar (maks 2 huruf); null kalau belum ada nama panggilan.
String? avatarInitialsOf(String? nickname) {
  final n = _clean(nickname);
  return n == null ? null : TxRow.initialsOf(n);
}

// ─── Mood Dompi ──────────────────────────────────────────────────────────

/// Panik kalau ada budget jebol atau saldo dompet minus (PRD §4.5), selain itu senang.
/// Paylater yang minus = utang biasa, bukan saldo minus (PRD §5 Paylater).
final homeDompiMoodProvider = Provider<DompiMood>((ref) {
  final worst = ref.watch(worstBudgetProvider).valueOrNull;
  final wallets = ref.watch(walletsProvider).valueOrNull ?? const <WalletWithBalance>[];
  final panic = worst?.status == BudgetStatus.jebol || wallets.any((w) => w.isOverdrawn);
  return panic ? DompiMood.panic : DompiMood.happy;
});

// ─── Kartu peringatan budget ─────────────────────────────────────────────

/// Isi kartu peringatan budget (hanya untuk status hati-hati / jebol).
class BudgetAlert {
  const BudgetAlert({
    required this.title,
    required this.chipLabel,
    required this.chipColor,
    required this.tone,
    required this.progress,
    required this.advice,
  });

  final String title;
  final String chipLabel;
  final Color chipColor;
  final BrutalProgressTone tone;
  final double progress;
  final String advice;
}

/// Bangun isi kartu dari [usage]; null kalau aman / tidak ada budget.
/// [hidden] = nominal di kalimat saran ikut disamarkan.
BudgetAlert? budgetAlertOf(BudgetUsage? usage, {required bool hidden}) {
  if (usage == null || usage.status == BudgetStatus.aman) return null;
  String money(int v) => hidden ? hiddenRupiah : rupiah(v);
  final jebol = usage.status == BudgetStatus.jebol;
  final name = usage.category.name;
  final String advice;
  if (jebol) {
    advice = 'Waduh! Udah lewat ${money(-usage.remaining)} dari limit. '
        'Tahan jajan dulu sampai periode depan ya!';
  } else {
    // Sisa hari periode budget (bukan bulan kalender), termasuk hari ini.
    advice = 'Sisa ${money(usage.remaining)} buat ${usage.remainingDays} hari, '
        'maks ${money(usage.dailyAllowance)} per hari. Rem dikit dulu ya!';
  }
  return BudgetAlert(
    title: 'Budget ${name.toLowerCase()}',
    chipLabel: '${usage.percent}% · ${jebol ? 'jebol' : 'hati-hati'}',
    chipColor: jebol ? AppColors.red : AppColors.peach,
    tone: jebol ? BrutalProgressTone.danger : BrutalProgressTone.warning,
    progress: usage.progress,
    advice: advice,
  );
}

/// Kartu peringatan Beranda (ikut berubah saat budget/transaksi/setting berubah).
final homeBudgetAlertProvider = Provider<BudgetAlert?>((ref) => budgetAlertOf(
      ref.watch(worstBudgetProvider).valueOrNull,
      hidden: ref.watch(homeHiddenProvider),
    ));

// ─── Transaksi terakhir ──────────────────────────────────────────────────

/// Satu baris transaksi di Beranda (siap dipasang ke [TxRow]).
class HomeTxItem {
  const HomeTxItem({
    required this.id,
    required this.title,
    required this.meta,
    required this.kind,
    required this.color,
    required this.auto,
    required this.amount,
    this.ocr = false,
    this.receiptId,
  });

  final int id;
  final String title;
  final String meta;
  final TxRowKind kind;
  final Color color;
  final bool auto;
  final int amount;

  /// Dicatat dari scan struk.
  final bool ocr;

  /// Struk asal transaksi (scan struk pintar); tap → Detail Struk.
  final int? receiptId;

  /// Teks badge untuk [TxRow.badge]: AUTO / OCR / null.
  String? get badge => auto ? 'AUTO' : (ocr ? 'OCR' : null);
}

/// Waktu singkat: hari ini "09.00", kemarin "kemarin", lainnya "5 Des".
String shortWhen(DateTime date, DateTime today) {
  final d = date.toLocal();
  final day = DateTime(d.year, d.month, d.day);
  final diff = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(day.year, day.month, day.day))
      .inDays;
  if (diff == 0) return DateFormat('HH.mm', 'id').format(d);
  if (diff == 1) return 'kemarin';
  return DateFormat('d MMM', 'id').format(d);
}

/// [when] = format waktu di meta; default [shortWhen] (Riwayat pakai jam saja).
/// String kosong = tanpa waktu (mis. struk tanpa jam).
HomeTxItem homeTxItemOf(TxView v, DateTime today, {String Function(DateTime date)? when}) {
  final t = v.tx;
  final kind = switch (t.type) {
    TxType.income => TxRowKind.income,
    TxType.expense => TxRowKind.expense,
    TxType.transfer => TxRowKind.transfer,
  };
  final fallback = kind == TxRowKind.transfer ? 'Transfer' : (v.category?.name ?? 'Tanpa kategori');
  final wallet = v.toWallet == null ? v.wallet.name : '${v.wallet.name} → ${v.toWallet!.name}';
  return HomeTxItem(
    id: t.id,
    title: t.note.isNotEmpty ? t.note : fallback,
    meta: [wallet, when?.call(t.date) ?? shortWhen(t.date, today)].where((s) => s.isNotEmpty).join(' · '),
    kind: kind,
    color: v.category != null ? colorFromHex(v.category!.color) : AppColors.sky,
    auto: t.source == TxSource.auto,
    ocr: t.source == TxSource.ocr,
    amount: t.amount,
    receiptId: t.receiptId,
  );
}

/// 5 transaksi terakhir dalam bentuk siap tampil (realtime dari stream DB).
final homeRecentProvider = Provider<AsyncValue<List<HomeTxItem>>>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(recentTransactionsProvider(homeRecentLimit))
      .whenData((list) => [for (final v in list) homeTxItemOf(v, today)]);
});
