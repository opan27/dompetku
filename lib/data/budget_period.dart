// Periode budget (PRD §5 "Periode budget"): aturan murni tanpa DB.
//
// Semua tanggal = hari kalender lokal (jam dibuang, UTC dikonversi ke lokal).
// Setiap periode punya bulan kunci `yyyy-MM` yang unik dan berurutan, jadi
// "periode sebelumnya/berikutnya" = bulan kunci −1/+1, dan limit budget di
// tabel `budgets` tetap disimpan per bulan kunci.
import '../core/utils/date.dart';
import 'business_rules.dart' show monthKey, parseMonthKey;

/// Cara menentukan awal periode budget.
enum BudgetPeriodMode {
  /// Mulai tanggal tetap D (1–28) tiap bulan.
  fixedDay,

  /// Mulai di hari kerja terakhir bulan sebelumnya (Sab/Min → Jumat).
  lastWorkday,

  /// Mulai saat pemasukan "Gaji" pertama di 25 M−1 s.d. 3 M (default).
  salary,
}

/// Pengaturan periode budget (tabel `settings`).
class BudgetPeriodSettings {
  const BudgetPeriodSettings({this.mode = BudgetPeriodMode.salary, int day = 1})
      : day = day < minDay ? minDay : (day > maxDay ? maxDay : day);

  /// Default PRD: otomatis saat gaji masuk.
  static const defaults = BudgetPeriodSettings();

  /// Bulan kalender biasa (= tanggal tetap 1).
  static const calendar = BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay);

  static const minDay = 1;
  static const maxDay = 28;

  final BudgetPeriodMode mode;

  /// Tanggal mulai untuk [BudgetPeriodMode.fixedDay] (dijepit 1–28).
  /// Tetap disimpan walau mode lain supaya pilihan user tidak hilang.
  final int day;

  BudgetPeriodSettings copyWith({BudgetPeriodMode? mode, int? day}) =>
      BudgetPeriodSettings(mode: mode ?? this.mode, day: day ?? this.day);

  @override
  bool operator ==(Object other) => other is BudgetPeriodSettings && other.mode == mode && other.day == day;

  @override
  int get hashCode => Object.hash(mode, day);

  @override
  String toString() => 'BudgetPeriodSettings($mode, $day)';
}

/// Satu periode budget: [start] s.d. [end] (keduanya inklusif, hari lokal).
class BudgetPeriod {
  const BudgetPeriod({
    required this.start,
    required this.end,
    required this.monthKey,
    this.endIsEstimate = false,
    this.startIsEstimate = false,
  });

  /// Hari pertama periode (00.00 lokal).
  final DateTime start;

  /// Hari terakhir periode (inklusif, 00.00 lokal).
  final DateTime end;

  /// Akhir masih perkiraan (mode gaji, gaji berikutnya belum tercatat).
  /// Layar Budget menampilkan "±" di depan tanggal akhir.
  final bool endIsEstimate;

  /// Awal masih perkiraan (periode yang belum mulai di mode gaji).
  final bool startIsEstimate;

  /// Bulan kunci `yyyy-MM`: bulan yang memuat [start] + 15 hari
  /// (lihat [BudgetPeriodResolver] untuk aturan tepatnya).
  final String monthKey;

  /// Awal bulan kunci (lokal), mis. `DateTime(2026, 12)`.
  DateTime get month => parseMonthKey(monthKey);

  /// Sehari setelah [end] (batas atas eksklusif untuk query `date < x`).
  DateTime get endExclusive => DateTime(end.year, end.month, end.day + 1);

  /// Jumlah hari dalam periode.
  int get lengthDays => _daysBetween(start, end) + 1;

  /// [day] (jam apa pun) ada di dalam periode ini.
  bool contains(DateTime day) {
    final d = dayOf(day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  /// Periode sudah lewat seluruhnya terhadap [today].
  bool isPast(DateTime today) => dayOf(today).isAfter(end);

  /// Periode belum mulai terhadap [today].
  bool isFuture(DateTime today) => dayOf(today).isBefore(start);

  /// Sisa hari periode **termasuk hari ini**: periode lampau → 0, periode
  /// depan → seluruh hari periode.
  int remainingDays(DateTime today) {
    final t = dayOf(today);
    if (t.isAfter(end)) return 0;
    if (t.isBefore(start)) return lengthDays;
    return _daysBetween(t, end) + 1;
  }

  /// Rentang tanggal, mis. `28 Nov – 30 Des`.
  ///
  /// Tahun: tidak ditulis jika [today] null atau periode menyentuh tahun
  /// [today]. Jika tidak menyentuh: `1 Mar – 31 Mar 2025` (tahun sama) atau
  /// `26 Des 2024 – 23 Jan 2025` (lintas tahun).
  /// [markEstimate] = beri "±" di depan tanggal akhir bila [endIsEstimate].
  String rangeLabel({DateTime? today, bool markEstimate = false}) {
    final ref = today?.toLocal().year;
    final showYear = ref != null && start.year != ref && end.year != ref;
    final startYear = showYear && start.year != end.year;
    final mark = markEstimate && endIsEstimate ? '±' : '';
    return '${tanggalSingkat(start, withYear: startYear)} – '
        '$mark${tanggalSingkat(end, withYear: showYear)}';
  }

  /// Label siap tampil, mis. `Periode 28 Nov – 30 Des` (tanpa tahun).
  String get label => 'Periode ${rangeLabel()}';

  /// [label] dengan aturan tahun & tanda "±" dari [rangeLabel].
  String labelFor(DateTime today, {bool markEstimate = false}) =>
      'Periode ${rangeLabel(today: today, markEstimate: markEstimate)}';

  @override
  bool operator ==(Object other) =>
      other is BudgetPeriod &&
      other.start == start &&
      other.end == end &&
      other.monthKey == monthKey &&
      other.endIsEstimate == endIsEstimate &&
      other.startIsEstimate == startIsEstimate;

  @override
  int get hashCode => Object.hash(start, end, monthKey, endIsEstimate, startIsEstimate);

  @override
  String toString() => 'BudgetPeriod($monthKey: $start – $end${endIsEstimate ? ' ±' : ''})';
}

/// Tanggal lokal 00.00 dari [d].
DateTime dayOf(DateTime d) {
  d = d.toLocal();
  return DateTime(d.year, d.month, d.day);
}

int _daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Hari kerja terakhir (Senin–Jumat) bulan [month]: tanggal terakhir, mundur
/// ke Jumat jika jatuh Sabtu/Minggu. Libur nasional tidak dideteksi.
DateTime lastWorkdayOfMonth(DateTime month) {
  month = month.toLocal();
  var d = DateTime(month.year, month.month + 1, 0);
  while (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return d;
}

/// Sisa per hari = (limit − terpakai) ÷ sisa hari [period] termasuk hari
/// ini, dibulatkan ke bawah, minimum 0.
int periodDailyAllowance({
  required int limit,
  required int spent,
  required BudgetPeriod period,
  required DateTime today,
}) {
  final left = limit - spent;
  final days = period.remainingDays(today);
  if (left <= 0 || days <= 0) return 0;
  return left ~/ days;
}

/// Menghitung periode dari pengaturan + tanggal-tanggal gaji. Murni &
/// deterministik: semua input (termasuk [today]) dari luar.
///
/// Periode bulan kunci M:
/// * **fixedDay D**: mulai tgl D. D ≤ 15 → mulai di bulan M; D ≥ 16 → mulai
///   di bulan M−1 (setara "mulai + 15 hari" dan tetap unik di Februari).
///   Akhir = sehari sebelum tgl D bulan berikutnya.
/// * **lastWorkday**: mulai hari kerja terakhir M−1, akhir sehari sebelum
///   hari kerja terakhir M.
/// * **salary**: mulai pada gaji pertama di 25 M−1 s.d. 3 M. Belum ada dan
///   [today] sudah lewat tgl 3 M → mulai tgl 1 M (cadangan). Belum ada dan
///   jendela masih terbuka → periode M belum mulai (perkiraan mulai =
///   maks(hari kerja terakhir M−1, besok)), sehingga periode M−1 masih
///   berjalan dengan akhir perkiraan (`endIsEstimate`). Akhir = sehari
///   sebelum awal periode M+1.
class BudgetPeriodResolver {
  BudgetPeriodResolver({
    this.settings = BudgetPeriodSettings.defaults,
    Iterable<DateTime> salaryDates = const [],
    required DateTime today,
  })  : today = dayOf(today),
        salaryDates = List.unmodifiable(salaryDates.map(dayOf).toSet().toList()..sort());

  /// Bulan kalender biasa (tanggal tetap 1).
  factory BudgetPeriodResolver.calendar(DateTime today) =>
      BudgetPeriodResolver(settings: BudgetPeriodSettings.calendar, today: today);

  final BudgetPeriodSettings settings;

  /// Tanggal pemasukan "Gaji" (hari lokal, urut naik, unik).
  final List<DateTime> salaryDates;

  /// Hari ini (00.00 lokal).
  final DateTime today;

  BudgetPeriodMode get mode => settings.mode;

  /// Resolver yang sama dengan pengaturan lain (mis. pratinjau di Akun).
  BudgetPeriodResolver withSettings(BudgetPeriodSettings s) =>
      BudgetPeriodResolver(settings: s, salaryDates: salaryDates, today: today);

  /// Periode yang sedang berjalan.
  BudgetPeriod get current => periodContaining(today);

  /// Periode yang memuat [day].
  BudgetPeriod periodContaining(DateTime day) {
    final d = dayOf(day);
    for (var i = 1; i >= -2; i--) {
      final p = periodForMonth(DateTime(d.year, d.month + i));
      if (p.contains(d)) return p;
    }
    // Tidak mungkin terjadi (periode selalu bersambung); jaga-jaga.
    throw StateError('Periode untuk $d tidak ditemukan');
  }

  /// Periode berbulan kunci [key] (`yyyy-MM`).
  BudgetPeriod periodForMonthKey(String key) => periodForMonth(parseMonthKey(key));

  /// Periode berbulan kunci = bulan dari [month] (tanggal diabaikan).
  BudgetPeriod periodForMonth(DateTime month) {
    month = month.toLocal();
    final m = DateTime(month.year, month.month);
    final s = _start(m);
    final n = _start(DateTime(m.year, m.month + 1));
    return BudgetPeriod(
      start: s.date,
      end: DateTime(n.date.year, n.date.month, n.date.day - 1),
      monthKey: monthKey(m),
      startIsEstimate: s.estimate,
      endIsEstimate: n.estimate,
    );
  }

  /// Periode sebelum [p].
  BudgetPeriod previous(BudgetPeriod p) {
    final m = p.month;
    return periodForMonth(DateTime(m.year, m.month - 1));
  }

  /// Periode sesudah [p].
  BudgetPeriod next(BudgetPeriod p) {
    final m = p.month;
    return periodForMonth(DateTime(m.year, m.month + 1));
  }

  /// [count] periode yang berakhir di [last] (urut lama → baru).
  List<BudgetPeriod> periodsEndingAt(BudgetPeriod last, int count) {
    final m = last.month;
    return [for (var i = count - 1; i >= 0; i--) periodForMonth(DateTime(m.year, m.month - i))];
  }

  /// Awal periode bulan kunci [m] (awal bulan lokal).
  ({DateTime date, bool estimate}) _start(DateTime m) {
    switch (settings.mode) {
      case BudgetPeriodMode.fixedDay:
        final d = settings.day;
        return (date: DateTime(m.year, d <= 15 ? m.month : m.month - 1, d), estimate: false);
      case BudgetPeriodMode.lastWorkday:
        return (date: lastWorkdayOfMonth(DateTime(m.year, m.month - 1)), estimate: false);
      case BudgetPeriodMode.salary:
        final from = DateTime(m.year, m.month - 1, 25);
        final to = DateTime(m.year, m.month, 3);
        for (final s in salaryDates) {
          if (s.isAfter(to)) break;
          if (!s.isBefore(from)) return (date: s, estimate: false);
        }
        if (today.isAfter(to)) return (date: DateTime(m.year, m.month), estimate: false);
        // Jendela gaji masih terbuka: periode ini belum mulai.
        final lw = lastWorkdayOfMonth(DateTime(m.year, m.month - 1));
        final tomorrow = DateTime(today.year, today.month, today.day + 1);
        return (date: lw.isAfter(tomorrow) ? lw : tomorrow, estimate: true);
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! BudgetPeriodResolver) return false;
    if (other.settings != settings || other.today != today) return false;
    if (other.salaryDates.length != salaryDates.length) return false;
    for (var i = 0; i < salaryDates.length; i++) {
      if (other.salaryDates[i] != salaryDates[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(settings, today, Object.hashAll(salaryDates));
}

/// Pintasan: periode yang memuat [day].
BudgetPeriod periodContaining(
  DateTime day, {
  BudgetPeriodSettings settings = BudgetPeriodSettings.defaults,
  Iterable<DateTime> salaryDates = const [],
  required DateTime today,
}) =>
    BudgetPeriodResolver(settings: settings, salaryDates: salaryDates, today: today).periodContaining(day);
