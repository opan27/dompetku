// Model tampilan (view model) & exception lapisan data.
// Semua nominal int rupiah.
import 'business_rules.dart' as rules;
import 'business_rules.dart' show BudgetStatus;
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
  const WalletInUseException()
      : super('Dompet ini masih punya transaksi, arsipkan aja ya.');
}

/// Kategori masih dipakai transaksi → tidak bisa dihapus.
class CategoryInUseException extends DataException {
  const CategoryInUseException()
      : super('Kategori ini masih dipakai transaksi, jadi belum bisa dihapus.');
}

/// Data input umum tidak valid (nominal ≤ 0, nama kosong, dll).
class InvalidInputException extends DataException {
  const InvalidInputException(super.message);
}

// ─── Dompet ──────────────────────────────────────────────────────────────

/// Dompet beserta saldo terhitung (PRD §5).
class WalletWithBalance {
  const WalletWithBalance(this.wallet, this.balance);
  final Wallet wallet;
  final int balance;

  int get id => wallet.id;
  String get name => wallet.name;
}

// ─── Transaksi ───────────────────────────────────────────────────────────

/// Ringkasan satu bulan. Transfer tidak dihitung.
class MonthSummary {
  const MonthSummary({required this.income, required this.expense});
  final int income;
  final int expense;

  int get net => income - expense;

  @override
  bool operator ==(Object other) =>
      other is MonthSummary &&
      other.income == income &&
      other.expense == expense;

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
        categoryId:
            identical(categoryId, _keep) ? this.categoryId : categoryId as int?,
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
  int get hashCode => Object.hash(
      query, type, source, walletId, categoryId, from, to, limit, offset);
}

/// Penanda "tidak diubah" untuk [TxFilter.copyWith].
const Object _keep = _Keep();

class _Keep {
  const _Keep();
}

// ─── Budget ──────────────────────────────────────────────────────────────

/// Budget satu kategori di satu bulan beserta pemakaiannya.
class BudgetUsage {
  const BudgetUsage({
    required this.budget,
    required this.category,
    required this.spent,
    required this.today,
  });

  final Budget budget;
  final Category category;

  /// Total pengeluaran kategori ini di bulan budget.
  final int spent;

  /// Tanggal acuan untuk [dailyAllowance].
  final DateTime today;

  int get limit => budget.limitAmount;
  int get remaining => limit - spent;
  BudgetStatus get status => rules.budgetStatusOf(spent: spent, limit: limit);
  int get percent => rules.budgetPercent(spent: spent, limit: limit);

  /// Rasio 0..1 (dipotong) untuk progress bar.
  double get progress =>
      limit <= 0 ? (spent > 0 ? 1 : 0) : (spent / limit).clamp(0, 1).toDouble();

  /// Sisa per hari (PRD §5).
  int get dailyAllowance => rules.dailyAllowance(
        limit: limit,
        spent: spent,
        month: rules.parseMonthKey(budget.month),
        today: today,
      );
}

// ─── Target ──────────────────────────────────────────────────────────────

class GoalProgress {
  const GoalProgress(this.goal);
  final Goal goal;

  int get saved => goal.saved;
  int get target => goal.target;
  int get remaining => (target - saved) < 0 ? 0 : target - saved;
  bool get isCompleted => target > 0 && saved >= target;

  /// Persen (dibulatkan ke bawah, maks 100).
  int get percent {
    if (target <= 0) return 0;
    final p = saved * 100 ~/ target;
    return p > 100 ? 100 : p;
  }

  double get progress =>
      target <= 0 ? 0 : (saved / target).clamp(0, 1).toDouble();
}

// ─── Utang ───────────────────────────────────────────────────────────────

class DebtView {
  const DebtView(this.debt);
  final Debt debt;

  int get remaining =>
      (debt.amount - debt.paid) < 0 ? 0 : debt.amount - debt.paid;
  bool get isPaid => debt.paid >= debt.amount;
  double get progress =>
      debt.amount <= 0 ? 1 : (debt.paid / debt.amount).clamp(0, 1).toDouble();

  /// Hari menuju jatuh tempo dari [today] (negatif = lewat). Null jika
  /// tidak ada tanggal jatuh tempo.
  int? daysUntilDue(DateTime today) {
    final due = debt.dueDate;
    if (due == null) return null;
    final a = DateTime(today.year, today.month, today.day);
    final b = DateTime(due.year, due.month, due.day);
    return DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;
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
  bool operator ==(Object other) =>
      other is DebtSummary &&
      other.theyOweMe == theyOweMe &&
      other.iOwe == iOwe;

  @override
  int get hashCode => Object.hash(theyOweMe, iOwe);
}
