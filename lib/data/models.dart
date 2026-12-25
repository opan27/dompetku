// Model tampilan (view model) & exception lapisan data.
// Semua nominal int rupiah.
import 'business_rules.dart' as rules;
import 'business_rules.dart' show BudgetStatus;
import 'budget_period.dart';
import 'database.dart';

// ─── Exception ───────────────────────────────────────────────────────────

/// Error lapisan data; [message] aman ditampilkan ke user.
class DataException implements Exception {
  const DataException(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Data transaksi tidak valid (nominal 0, transfer ke dompet sama, dll).
class TxValidationException extends DataException {
  const TxValidationException(super.message);
}

/// Dompet masih punya transaksi/tagihan → hanya boleh diarsipkan.
class WalletInUseException extends DataException {
  const WalletInUseException() : super('Dompet ini masih punya transaksi, arsipkan aja ya.');
}

/// Kategori masih dipakai transaksi → tidak bisa dihapus.
class CategoryInUseException extends DataException {
  const CategoryInUseException() : super('Kategori ini masih dipakai transaksi, jadi belum bisa dihapus.');
}

/// Data input umum tidak valid (nominal ≤ 0, nama kosong, dll).
class InvalidInputException extends DataException {
  const InvalidInputException(super.message);
}

/// Transaksi/piutang bagian dari struk (`receiptId` terisi) → hanya boleh
/// diubah/dihapus lewat modul struk supaya total struk tetap konsisten.
class ReceiptLinkedException extends InvalidInputException {
  const ReceiptLinkedException(super.message, {required this.receiptId});

  /// Pesan untuk transaksi bagian dari struk.
  const ReceiptLinkedException.transaction(int receiptId)
      : this('Transaksi ini bagian dari struk. Ubah atau hapus lewat '
            'struknya ya.', receiptId: receiptId);

  /// Pesan untuk piutang hasil split struk.
  const ReceiptLinkedException.debt(int receiptId)
      : this('Piutang ini dari struk. Ubah atau hapus lewat struknya ya.',
            receiptId: receiptId);

  /// Id struk asal, untuk membuka Detail Struk.
  final int receiptId;
}

// ─── Dompet ──────────────────────────────────────────────────────────────

/// Dompet beserta saldo terhitung (PRD §5).
class WalletWithBalance {
  const WalletWithBalance(this.wallet, this.balance);
  final Wallet wallet;
  final int balance;

  int get id => wallet.id;
  String get name => wallet.name;

  /// Dompet jenis paylater (saldo minus = utang, bukan "saldo minus").
  bool get isPaylater => wallet.kind == WalletKind.paylater;

  /// Utang paylater = −saldo jika paylater & saldo minus, selain itu 0.
  int get debt => isPaylater && balance < 0 ? -balance : 0;

  /// Sisa limit = creditLimit − utang (minimum 0); null jika bukan paylater
  /// atau limit tidak diisi.
  int? get remainingLimit {
    final limit = wallet.creditLimit;
    if (!isPaylater || limit == null) return null;
    final left = limit - debt;
    return left < 0 ? 0 : left;
  }

  /// Saldo minus yang perlu diperingatkan (Dompi panik). Paylater yang
  /// minus TIDAK dihitung (PRD §5 Paylater).
  bool get isOverdrawn => !isPaylater && balance < 0;
}

/// Ringkasan saldo Beranda (PRD §5 Aturan bisnis & §6.3). Hanya dompet
/// yang tidak diarsipkan.
class BalanceSummary {
  const BalanceSummary({
    required this.saldo,
    required this.paylaterDebt,
    required this.remainingLimit,
    required this.hasPaylater,
  });

  /// Hitung dari daftar dompet aktif (dompet arsip diabaikan).
  factory BalanceSummary.fromWallets(Iterable<WalletWithBalance> wallets) {
    var saldo = 0;
    var debt = 0;
    int? remaining;
    var hasPaylater = false;
    for (final w in wallets) {
      if (w.wallet.archived) continue;
      if (!w.isPaylater) {
        saldo += w.balance;
        continue;
      }
      hasPaylater = true;
      debt += w.debt;
      final r = w.remainingLimit;
      if (r != null) remaining = (remaining ?? 0) + r;
    }
    return BalanceSummary(
      saldo: saldo,
      paylaterDebt: debt,
      remainingLimit: remaining,
      hasPaylater: hasPaylater,
    );
  }

  /// Σ saldo dompet non-paylater (kartu "Saldo").
  final int saldo;

  /// Σ utang dompet paylater (≥ 0).
  final int paylaterDebt;

  /// Σ sisa limit dompet paylater yang limitnya diisi; null jika tidak ada.
  final int? remainingLimit;

  /// Ada dompet paylater aktif (walau belum berutang).
  final bool hasPaylater;

  /// Uang bebas = saldo − utang paylater (bisa minus).
  int get freeMoney => saldo - paylaterDebt;

  @override
  bool operator ==(Object other) =>
      other is BalanceSummary &&
      other.saldo == saldo &&
      other.paylaterDebt == paylaterDebt &&
      other.remainingLimit == remainingLimit &&
      other.hasPaylater == hasPaylater;

  @override
  int get hashCode =>
      Object.hash(saldo, paylaterDebt, remainingLimit, hasPaylater);

  @override
  String toString() => 'BalanceSummary(saldo: $saldo, paylaterDebt: '
      '$paylaterDebt, remainingLimit: $remainingLimit, hasPaylater: '
      '$hasPaylater)';
}

// ─── Transaksi ───────────────────────────────────────────────────────────

/// Ringkasan satu bulan. Transfer tidak dihitung.
class MonthSummary {
  const MonthSummary({required this.income, required this.expense});
  final int income;
  final int expense;

  int get net => income - expense;

  @override
  bool operator ==(Object other) => other is MonthSummary && other.income == income && other.expense == expense;

  @override
  int get hashCode => Object.hash(income, expense);
}

/// Filter untuk daftar transaksi (Riwayat). Immutable + `==` supaya aman
/// dipakai sebagai argumen `family` provider.
class TxFilter {
  const TxFilter({
    this.query = '',
    this.type,
    this.source,
    this.walletId,
    this.categoryId,
    this.from,
    this.to,
    this.limit = 50,
    this.offset = 0,
  });

  /// Cari di catatan, nama kategori, nama dompet.
  final String query;

  /// Hanya tipe ini (null = semua).
  final TxType? type;

  /// Hanya sumber ini, mis. `TxSource.auto` untuk chip "Auto".
  final TxSource? source;

  /// Transaksi yang melibatkan dompet ini (asal atau tujuan transfer).
  final int? walletId;
  final int? categoryId;

  /// Rentang tanggal [from, to).
  final DateTime? from;
  final DateTime? to;

  /// Lazy load: ambil [limit] baris mulai [offset].
  final int limit;
  final int offset;

  /// Salin dengan perubahan. Field nullable bisa dikosongkan dengan
  /// mengoper `null` secara eksplisit, mis. `f.copyWith(type: null)`;
  /// field yang tidak dioper tetap seperti semula.
  TxFilter copyWith({
    String? query,
    Object? type = _keep,
    Object? source = _keep,
    Object? walletId = _keep,
    Object? categoryId = _keep,
    Object? from = _keep,
    Object? to = _keep,
    int? limit,
    int? offset,
  }) =>
      TxFilter(
        query: query ?? this.query,
        type: identical(type, _keep) ? this.type : type as TxType?,
        source: identical(source, _keep) ? this.source : source as TxSource?,
        walletId: identical(walletId, _keep) ? this.walletId : walletId as int?,
        categoryId: identical(categoryId, _keep) ? this.categoryId : categoryId as int?,
        from: identical(from, _keep) ? this.from : from as DateTime?,
        to: identical(to, _keep) ? this.to : to as DateTime?,
        limit: limit ?? this.limit,
        offset: offset ?? this.offset,
      );

  /// Filter "semua" dengan [limit]/[offset] sama (reset semua filter).
  TxFilter cleared() => TxFilter(limit: limit, offset: offset);

  @override
  bool operator ==(Object other) =>
      other is TxFilter &&
      other.query == query &&
      other.type == type &&
      other.source == source &&
      other.walletId == walletId &&
      other.categoryId == categoryId &&
      other.from == from &&
      other.to == to &&
      other.limit == limit &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(query, type, source, walletId, categoryId, from, to, limit, offset);
}

/// Penanda "tidak diubah" untuk [TxFilter.copyWith].
const Object _keep = _Keep();

class _Keep {
  const _Keep();
}

/// Satu hari di Riwayat: transaksinya + total bersih hari itu.
class TxDayGroup {
  const TxDayGroup({required this.day, required this.items});

  /// Tanggal lokal jam 00.00.
  final DateTime day;

  /// Transaksi hari itu, urutan sama seperti input (terbaru dulu).
  final List<TxView> items;

  int get income => _sum(TxType.income);
  int get expense => _sum(TxType.expense);

  /// Total bersih = pemasukan − pengeluaran (transfer tidak dihitung).
  int get net => income - expense;

  int _sum(TxType type) => items.where((v) => v.tx.type == type).fold<int>(0, (sum, v) => sum + v.tx.amount);
}

/// Kelompokkan transaksi per hari kalender lokal, urutan hari mengikuti
/// urutan [list] (umumnya terbaru dulu). Dipakai Riwayat (PRD §6.7).
List<TxDayGroup> groupTxByDay(List<TxView> list) {
  final groups = <TxDayGroup>[];
  for (final v in list) {
    final d = v.tx.date.toLocal();
    final day = DateTime(d.year, d.month, d.day);
    if (groups.isEmpty || groups.last.day != day) {
      groups.add(TxDayGroup(day: day, items: [v]));
    } else {
      groups.last.items.add(v);
    }
  }
  return groups;
}

// ─── Budget ──────────────────────────────────────────────────────────────

/// Budget satu kategori di satu bulan beserta pemakaiannya.
class BudgetUsage {
  const BudgetUsage({
    required this.budget,
    required this.category,
    required this.spent,
    required this.today,
    this.period,
  });

  final Budget budget;
  final Category category;

  /// Total pengeluaran kategori ini di periode budget.
  final int spent;

  /// Tanggal acuan untuk [dailyAllowance].
  final DateTime today;

  /// Periode budget (bulan kunci = `budget.month`). null = bulan kalender
  /// `budget.month` (API lama berbasis bulan).
  final BudgetPeriod? period;

  /// Sisa hari periode termasuk hari ini (0 untuk periode lampau).
  int get remainingDays =>
      period?.remainingDays(today) ?? rules.remainingDaysInMonth(rules.parseMonthKey(budget.month), today);

  int get limit => budget.limitAmount;
  int get remaining => limit - spent;
  BudgetStatus get status => rules.budgetStatusOf(spent: spent, limit: limit);
  int get percent => rules.budgetPercent(spent: spent, limit: limit);

  /// Rasio 0..1 (dipotong) untuk progress bar.
  double get progress => limit <= 0 ? (spent > 0 ? 1 : 0) : (spent / limit).clamp(0, 1).toDouble();

  /// Sisa per hari (PRD §5): (limit − terpakai) ÷ [remainingDays], floor,
  /// min 0.
  int get dailyAllowance {
    final p = period;
    if (p != null) return periodDailyAllowance(limit: limit, spent: spent, period: p, today: today);
    return rules.dailyAllowance(
      limit: limit,
      spent: spent,
      month: rules.parseMonthKey(budget.month),
      today: today,
    );
  }

  /// Kelebihan pemakaian di atas limit (0 jika belum jebol), mis. balon
  /// "Budget nongkrong udah jebol Rp 50rb".
  int get overspent => spent > limit ? spent - limit : 0;
}

/// Ringkasan layar Budget satu bulan (PRD §6.9).
///
/// [items] = kategori pengeluaran yang punya budget di bulan ini, urut
/// sesuai urutan kategori (stabil, tidak loncat saat angka berubah).
/// [unbudgeted] = kategori pengeluaran yang belum punya budget (untuk
/// tombol "Atur limit"), beserta pengeluarannya bulan ini.
class BudgetOverview {
  const BudgetOverview({
    required this.month,
    required this.today,
    required this.items,
    required this.unbudgeted,
    required this.copyableFromPrevious,
    this.period,
  });

  /// Kunci bulan `yyyy-MM` (= bulan kunci [period] jika ada).
  final String month;

  /// Periode budget yang ditampilkan; null = bulan kalender [month] (API
  /// lama). Label: `period!.labelFor(today, markEstimate: true)`.
  final BudgetPeriod? period;

  /// Tanggal acuan (hari ini, lokal).
  final DateTime today;
  final List<BudgetUsage> items;
  final List<CategoryTotal> unbudgeted;

  /// Jumlah budget bulan lalu yang bisa disalin ke bulan ini (kategorinya
  /// belum punya budget di bulan ini). 0 → sembunyikan tombol "Salin dari
  /// bulan lalu".
  final int copyableFromPrevious;

  /// Awal bulan (lokal).
  DateTime get monthStart => rules.parseMonthKey(month);

  bool get canCopyFromPrevious => copyableFromPrevious > 0;
  bool get isEmpty => items.isEmpty;

  int get totalLimit => items.fold<int>(0, (s, b) => s + b.limit);
  int get totalSpent => items.fold<int>(0, (s, b) => s + b.spent);
  int get totalRemaining => totalLimit - totalSpent;
  int get totalPercent => rules.budgetPercent(spent: totalSpent, limit: totalLimit);
  BudgetStatus get totalStatus => rules.budgetStatusOf(spent: totalSpent, limit: totalLimit);

  /// Budget yang jebol, kelebihan terbesar dulu.
  List<BudgetUsage> get jebol =>
      items.where((b) => b.status == BudgetStatus.jebol).toList()..sort((a, b) => b.overspent.compareTo(a.overspent));

  /// Ada yang jebol → Dompi `panic` + balon.
  bool get hasJebol => items.any((b) => b.status == BudgetStatus.jebol);

  /// Budget dengan status terburuk (lalu persen terbesar); null jika kosong.
  BudgetUsage? get worst {
    BudgetUsage? w;
    for (final b in items) {
      if (w == null || b.status.index > w.status.index || (b.status == w.status && b.percent > w.percent)) {
        w = b;
      }
    }
    return w;
  }

  /// Periode/bulan ini sedang berjalan (sisa per hari hanya bermakna di
  /// sini).
  bool get isCurrentMonth => period?.contains(today) ?? month == rules.monthKey(today);

  /// Sama dengan [isCurrentMonth] (nama untuk mode periode).
  bool get isCurrentPeriod => isCurrentMonth;

  /// Sisa hari periode termasuk hari ini (0 untuk periode lampau).
  int get remainingDays => period?.remainingDays(today) ?? rules.remainingDaysInMonth(monthStart, today);
}

// ─── Target ──────────────────────────────────────────────────────────────

class GoalProgress {
  const GoalProgress(this.goal);
  final Goal goal;

  int get id => goal.id;
  String get name => goal.name;
  int get saved => goal.saved;
  int get target => goal.target;
  DateTime? get deadline => goal.deadline;
  int get remaining => (target - saved) < 0 ? 0 : target - saved;

  /// Selesai (≥ 100%) → UI pakai Dompi `celebrate`.
  bool get isCompleted => target > 0 && saved >= target;

  /// Persen untuk tampilan (dibulatkan ke bawah, maks 100).
  int get percent {
    final p = rawPercent;
    return p > 100 ? 100 : p;
  }

  /// Persen asli (dibulatkan ke bawah, bisa > 100 kalau lebih nabung).
  int get rawPercent => target <= 0 ? 0 : saved * 100 ~/ target;

  double get progress => target <= 0 ? 0 : (saved / target).clamp(0, 1).toDouble();

  /// Sisa hari menuju tenggat dari [today] (0 = hari ini, negatif = lewat);
  /// null jika tanpa tenggat. Per hari kalender lokal (input UTC aman).
  int? daysLeft(DateTime today) {
    final d = goal.deadline?.toLocal();
    if (d == null) return null;
    final t = today.toLocal();
    return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
  }

  /// Tenggat sudah lewat dan target belum tercapai.
  bool isOverdue(DateTime today) {
    final d = daysLeft(today);
    return d != null && d < 0 && !isCompleted;
  }
}

/// Ringkasan tab Target (PRD §6.9).
class GoalsOverview {
  const GoalsOverview({required this.goals, required this.today});

  /// Urut tenggat terdekat (tanpa tenggat di akhir).
  final List<GoalProgress> goals;

  /// Acuan untuk [GoalProgress.daysLeft] (hari ini, lokal).
  final DateTime today;

  bool get isEmpty => goals.isEmpty;
  int get totalSaved => goals.fold<int>(0, (s, g) => s + g.saved);
  int get totalTarget => goals.fold<int>(0, (s, g) => s + g.target);

  List<GoalProgress> get completed => goals.where((g) => g.isCompleted).toList();

  /// Ada target 100% → Dompi `celebrate`.
  bool get anyCompleted => goals.any((g) => g.isCompleted);

  /// Target belum selesai yang paling dekat tercapai (persen terbesar),
  /// untuk balon "HP baru tinggal 36% lagi"; null jika tidak ada.
  GoalProgress? get closest {
    GoalProgress? best;
    for (final g in goals) {
      if (g.isCompleted) continue;
      if (best == null || g.rawPercent > best.rawPercent) best = g;
    }
    return best;
  }
}

/// Satu setoran target + transfer ke Celengan yang terkait (jika setoran
/// itu memotong saldo dompet).
class GoalDepositView {
  const GoalDepositView({required this.deposit, this.transfer, this.fromWallet});
  final GoalDeposit deposit;

  /// Transaksi transfer dompet asal → Celengan; null jika setoran tanpa
  /// potong saldo (atau transfernya sudah dihapus dari Riwayat).
  final Transaction? transfer;

  /// Dompet asal transfer.
  final Wallet? fromWallet;

  int get id => deposit.id;
  int get amount => deposit.amount;
  DateTime get date => deposit.date;
  bool get cutsBalance => transfer != null;
}

// ─── Utang ───────────────────────────────────────────────────────────────

class DebtView {
  const DebtView(this.debt);
  final Debt debt;

  int get remaining => (debt.amount - debt.paid) < 0 ? 0 : debt.amount - debt.paid;
  bool get isPaid => debt.paid >= debt.amount;

  /// Arah (utang/piutang) tidak boleh dibalik lagi: utangnya sudah memakai
  /// dompet atau sudah dicicil, jadi membaliknya mengacaukan saldo & riwayat.
  bool get directionLocked => debt.walletId != null || debt.paid > 0;
  double get progress => debt.amount <= 0 ? 1 : (debt.paid / debt.amount).clamp(0, 1).toDouble();

  /// Hari menuju jatuh tempo dari [today] (negatif = lewat). Null jika
  /// tidak ada tanggal jatuh tempo.
  ///
  /// Dihitung per hari kalender **lokal**: [today] dan tanggal jatuh tempo
  /// di-`toLocal()` dulu (input UTC aman), jam diabaikan, lalu selisihnya
  /// dihitung lewat tanggal UTC supaya pergantian DST tidak menggeser hari.
  int? daysUntilDue(DateTime today) {
    final due = debt.dueDate?.toLocal();
    if (due == null) return null;
    final now = today.toLocal();
    return DateTime.utc(due.year, due.month, due.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  /// Chip merah muda jika jatuh tempo ≤ 3 hari lagi (PRD §6.10).
  bool isDueSoon(DateTime today) {
    final d = daysUntilDue(today);
    return d != null && !isPaid && d <= 3;
  }
}

/// Ringkasan utang-piutang yang belum lunas.
class DebtSummary {
  const DebtSummary({required this.theyOweMe, required this.iOwe});

  /// "Orang utang ke kamu".
  final int theyOweMe;

  /// "Kamu utang".
  final int iOwe;

  @override
  bool operator ==(Object other) => other is DebtSummary && other.theyOweMe == theyOweMe && other.iOwe == iOwe;

  @override
  int get hashCode => Object.hash(theyOweMe, iOwe);
}

// ─── Mutasi saldo dari utang/piutang (v6) ─────────────────────────────────

/// Jenis mutasi saldo dari utang/piutang ber-dompet.
enum DebtMovementKind {
  /// Piutang dibuat: uang keluar dari dompet ("Dipinjamkan ke Andi").
  lent,

  /// Utang dibuat: uang masuk ke dompet ("Pinjam dari Andi").
  borrowed,

  /// Cicilan piutang diterima: uang masuk ("Andi bayar").
  repaidToMe,

  /// Cicilan utang dibayar: uang keluar ("Bayar utang ke Andi").
  iRepaid;

  /// True = saldo dompet bertambah.
  bool get isInflow => this == borrowed || this == repaidToMe;
}

/// Satu baris netral di Riwayat dari utang/piutang yang memakai dompet.
/// BUKAN pemasukan/pengeluaran: tidak masuk statistik, budget, total
/// masuk/keluar, streak, insight, maupun export transaksi — hanya saldo.
class DebtMovementView {
  const DebtMovementView({
    required this.kind,
    required this.person,
    required this.amount,
    required this.wallet,
    required this.date,
    required this.debtId,
    this.paymentId,
    this.receiptId,
    this.note = '',
  });

  final DebtMovementKind kind;
  final String person;

  /// Rupiah, selalu positif; arah lihat [signedAmount].
  final int amount;
  final Wallet wallet;

  /// Tanggal utang dibuat (`debts.created_at`) atau tanggal cicilan.
  final DateTime date;
  final int debtId;

  /// Id cicilan; null = mutasi "dibuat".
  final int? paymentId;

  /// Struk asal piutang (piutang split), null jika manual.
  final int? receiptId;

  /// Catatan utang.
  final String note;

  int get walletId => wallet.id;
  bool get isInflow => kind.isInflow;

  /// +amount bila saldo bertambah, −amount bila berkurang.
  int get signedAmount => isInflow ? amount : -amount;

  /// Kunci stabil untuk daftar: `debt:<id>` atau `payment:<id>`.
  String get key => paymentId == null ? 'debt:$debtId' : 'payment:$paymentId';

  /// Judul baris Riwayat.
  String get label => switch (kind) {
        DebtMovementKind.lent => 'Dipinjamkan ke $person',
        DebtMovementKind.borrowed => 'Pinjam dari $person',
        DebtMovementKind.repaidToMe => '$person bayar',
        DebtMovementKind.iRepaid => 'Bayar utang ke $person',
      };

  @override
  bool operator ==(Object other) =>
      other is DebtMovementView &&
      other.kind == kind &&
      other.person == person &&
      other.amount == amount &&
      other.wallet == wallet &&
      other.date == date &&
      other.debtId == debtId &&
      other.paymentId == paymentId &&
      other.receiptId == receiptId &&
      other.note == note;

  @override
  int get hashCode => Object.hash(
      kind, person, amount, wallet, date, debtId, paymentId, receiptId, note);
}

/// Filter mutasi utang di Riwayat. Immutable + `==` (argumen `family`).
class DebtMovementFilter {
  const DebtMovementFilter({
    this.query = '',
    this.walletId,
    this.from,
    this.to,
  });

  /// Padanan [TxFilter] Riwayat: dompet, pencarian & periode ikut;
  /// null jika filter itu tidak mungkin memuat mutasi utang (jenis
  /// expense/income/transfer, sumber mis. chip "Auto", atau kategori) —
  /// mutasi utang bukan pemasukan/pengeluaran.
  static DebtMovementFilter? fromTxFilter(TxFilter f) {
    if (f.type != null || f.source != null || f.categoryId != null) {
      return null;
    }
    return DebtMovementFilter(
        query: f.query, walletId: f.walletId, from: f.from, to: f.to);
  }

  /// Cari di nama orang, judul baris, catatan, nama dompet.
  final String query;
  final int? walletId;

  /// Rentang tanggal [from, to).
  final DateTime? from;
  final DateTime? to;

  bool matches(DebtMovementView m) {
    if (walletId != null && m.walletId != walletId) return false;
    if (from != null && m.date.isBefore(from!)) return false;
    if (to != null && !m.date.isBefore(to!)) return false;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [m.person, m.label, m.note, m.wallet.name]
        .any((s) => s.toLowerCase().contains(q));
  }

  @override
  bool operator ==(Object other) =>
      other is DebtMovementFilter &&
      other.query == query &&
      other.walletId == walletId &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(query, walletId, from, to);
}

/// Satu baris Riwayat: transaksi atau mutasi utang.
sealed class HistoryEntry {
  const HistoryEntry();
  DateTime get date;
}

class TxHistoryEntry extends HistoryEntry {
  const TxHistoryEntry(this.tx);
  final TxView tx;
  @override
  DateTime get date => tx.tx.date;
}

class DebtMovementHistoryEntry extends HistoryEntry {
  const DebtMovementHistoryEntry(this.movement);
  final DebtMovementView movement;
  @override
  DateTime get date => movement.date;
}

/// Gabung transaksi & mutasi utang (keduanya terbaru dulu) jadi satu daftar
/// terbaru dulu; tanggal sama → transaksi dulu. Bila [hasMoreTx] (halaman
/// transaksi belum habis), mutasi yang lebih lama dari transaksi terakhir
/// yang dimuat ditahan dulu supaya muncul di halaman berikutnya.
List<HistoryEntry> mergeHistory(
  List<TxView> txs,
  List<DebtMovementView> movements, {
  bool hasMoreTx = false,
}) {
  final cutoff = hasMoreTx && txs.isNotEmpty ? txs.last.tx.date : null;
  final moves = [
    for (final m in movements)
      if (cutoff == null || !m.date.isBefore(cutoff)) m,
  ];
  final out = <HistoryEntry>[];
  var i = 0, j = 0;
  while (i < txs.length || j < moves.length) {
    if (j >= moves.length ||
        (i < txs.length && !txs[i].tx.date.isBefore(moves[j].date))) {
      out.add(TxHistoryEntry(txs[i++]));
    } else {
      out.add(DebtMovementHistoryEntry(moves[j++]));
    }
  }
  return out;
}

/// Satu hari Riwayat gabungan.
class HistoryDayGroup {
  const HistoryDayGroup({required this.day, required this.entries});

  /// Tanggal lokal jam 00.00.
  final DateTime day;
  final List<HistoryEntry> entries;

  /// Pemasukan − pengeluaran hari itu. Transfer & mutasi utang TIDAK
  /// dihitung (bukan pemasukan/pengeluaran).
  int get net {
    var sum = 0;
    for (final e in entries) {
      if (e is! TxHistoryEntry) continue;
      final t = e.tx.tx;
      if (t.type == TxType.income) sum += t.amount;
      if (t.type == TxType.expense) sum -= t.amount;
    }
    return sum;
  }
}

/// Kelompokkan [entries] (terbaru dulu) per hari kalender lokal.
List<HistoryDayGroup> groupHistoryByDay(List<HistoryEntry> entries) {
  final groups = <HistoryDayGroup>[];
  for (final e in entries) {
    final d = e.date.toLocal();
    final day = DateTime(d.year, d.month, d.day);
    if (groups.isEmpty || groups.last.day != day) {
      groups.add(HistoryDayGroup(day: day, entries: [e]));
    } else {
      groups.last.entries.add(e);
    }
  }
  return groups;
}

// ─── Catat otomatis dari notifikasi (PRD §7.1) ───────────────────────────

/// Draft notifikasi + kategori tebakan & dompet hasil pemetaan sumber
/// (keduanya null jika belum ada / sudah dihapus).
class NotifDraftView {
  const NotifDraftView(this.draft, this.category, this.wallet);
  final NotifDraft draft;
  final Category? category;
  final Wallet? wallet;

  int get id => draft.id;
}

// ─── Tagihan rutin & jatuh tempo ─────────────────────────────────────────

/// Tagihan rutin + kategori & dompetnya.
class RecurringBillView {
  const RecurringBillView(this.bill, this.category, this.wallet);
  final RecurringBill bill;
  final Category? category;
  final Wallet wallet;

  int get id => bill.id;
}

/// Asal item jatuh tempo.
enum DueKind { bill, debt, paylater }

/// Item jatuh tempo (bahan pengingat H-3 & hari H). Model polos; lapisan
/// services memetakannya ke model pengingatnya sendiri.
class DueSource {
  const DueSource({
    required this.key,
    required this.title,
    required this.amount,
    required this.dueDate,
    required this.kind,
  });

  /// Kunci stabil per sumber, mis. `bill:3`, `debt:7`, `paylater:5`.
  final String key;
  final String title;

  /// Rupiah: nominal tagihan, sisa utang, atau utang paylater.
  final int amount;

  /// Tanggal jatuh tempo (lokal, jam 00.00).
  final DateTime dueDate;
  final DueKind kind;

  @override
  bool operator ==(Object other) =>
      other is DueSource &&
      other.key == key &&
      other.title == title &&
      other.amount == amount &&
      other.dueDate == dueDate &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(key, title, amount, dueDate, kind);

  @override
  String toString() =>
      'DueSource($key, $title, $amount, ${dueDate.toIso8601String()}, ${kind.name})';
}
