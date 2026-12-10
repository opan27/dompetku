// Aturan bisnis murni (tanpa DB) sesuai PRD §5.
// Semua nominal int rupiah. Fungsi di sini dipakai repository dan bisa
// dites langsung tanpa database.

/// Status budget per kategori per bulan.
enum BudgetStatus {
  /// Terpakai < 80% limit.
  aman,

  /// Terpakai 80–100% limit.
  hatiHati,

  /// Terpakai > 100% limit.
  jebol,
}

/// Status budget: `aman` (< 80%), `hatiHati` (80–100%), `jebol` (> 100%).
/// Dihitung dengan aritmetika int supaya tidak ada pembulatan float.
BudgetStatus budgetStatusOf({required int spent, required int limit}) {
  if (limit <= 0) return spent > 0 ? BudgetStatus.jebol : BudgetStatus.aman;
  if (spent > limit) return BudgetStatus.jebol;
  if (spent * 100 >= limit * 80) return BudgetStatus.hatiHati;
  return BudgetStatus.aman;
}

/// Persentase terpakai (dibulatkan ke bawah, bisa > 100).
int budgetPercent({required int spent, required int limit}) {
  if (limit <= 0) return spent > 0 ? 100 : 0;
  return spent * 100 ~/ limit;
}

/// Jumlah hari dalam bulan [month].
int daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

/// Sisa hari di bulan berjalan, **termasuk hari ini**.
/// Bulan lampau → 0, bulan depan → seluruh hari di bulan itu.
int remainingDaysInMonth(DateTime month, DateTime today) {
  // Normalisasi ke waktu lokal: DateTime UTC dihitung per hari kalender lokal.
  month = month.toLocal();
  today = today.toLocal();
  final m = DateTime(month.year, month.month);
  final t = DateTime(today.year, today.month);
  if (m.isBefore(t)) return 0;
  if (m.isAfter(t)) return daysInMonth(m);
  return daysInMonth(m) - today.day + 1;
}

/// Sisa per hari = (limit − terpakai) ÷ sisa hari di bulan (dibulatkan ke
/// bawah, minimum 0).
int dailyAllowance({
  required int limit,
  required int spent,
  required DateTime month,
  required DateTime today,
}) {
  final left = limit - spent;
  final days = remainingDaysInMonth(month, today);
  if (left <= 0 || days <= 0) return 0;
  return left ~/ days;
}

/// Streak = jumlah hari berturut-turut (berakhir hari ini atau kemarin) yang
/// punya ≥ 1 transaksi.
/// Semua tanggal dihitung per hari kalender lokal (DateTime UTC dikonversi).
/// Transaksi bertanggal setelah [today] diabaikan.
int computeStreak(Iterable<DateTime> txDates, DateTime today) {
  final days = txDates.map(_dayKey).toSet();
  today = today.toLocal();
  var cursor = DateTime(today.year, today.month, today.day);
  if (!days.contains(_dayKey(cursor))) {
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    if (!days.contains(_dayKey(cursor))) return 0;
  }
  var streak = 0;
  while (days.contains(_dayKey(cursor))) {
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

int _dayKey(DateTime d) {
  d = d.toLocal();
  return d.year * 10000 + d.month * 100 + d.day;
}

/// Kunci bulan format `yyyy-MM` (dipakai kolom `budgets.month`).
/// DateTime UTC dikonversi ke lokal dulu.
String monthKey(DateTime d) => _monthKeyLocal(d.toLocal());

String _monthKeyLocal(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

/// Kebalikan [monthKey]: `'2026-03'` → `DateTime(2026, 3)`.
DateTime parseMonthKey(String key) {
  final parts = key.split('-');
  if (parts.length != 2) {
    throw FormatException('Format bulan harus yyyy-MM', key);
  }
  return DateTime(int.parse(parts[0]), int.parse(parts[1]));
}

/// Rentang [awal, akhir) satu bulan.
/// DateTime UTC dikonversi ke lokal dulu.
({DateTime start, DateTime end}) monthRange(DateTime month) {
  month = month.toLocal();
  return (
    start: DateTime(month.year, month.month),
    end: DateTime(month.year, month.month + 1),
  );
}

/// Jatuh tempo bulanan berikutnya yang ≥ [today] (per hari kalender lokal)
/// untuk tanggal [dayOfMonth] 1–31. Tanggal yang tidak ada di bulan itu
/// di-clamp ke hari terakhir (31 → 28/29 Feb, 30 Apr, dst).
DateTime monthlyDueOnOrAfter(int dayOfMonth, DateTime today) {
  final t = today.toLocal();
  DateTime dueIn(int year, int month) {
    final last = daysInMonth(DateTime(year, month));
    return DateTime(year, month, dayOfMonth > last ? last : dayOfMonth);
  }

  final thisMonth = dueIn(t.year, t.month);
  if (!thisMonth.isBefore(DateTime(t.year, t.month, t.day))) return thisMonth;
  // DateTime menormalkan bulan 13 → Januari tahun berikutnya.
  final next = DateTime(t.year, t.month + 1);
  return dueIn(next.year, next.month);
}
