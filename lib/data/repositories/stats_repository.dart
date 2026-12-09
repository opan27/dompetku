// Statistik (PRD §6.6): total keluar per bulan, per kategori, delta %, dan
// insight (hari paling boros, kategori yang naik paling tajam).
//
// Semua nominal int rupiah. Transfer TIDAK dihitung pengeluaran.
// Batas bulan/hari dihitung di Dart dengan waktu lokal lalu dikirim ke SQL
// sebagai rentang tanggal, jadi agregasi tetap di SQLite tanpa bergantung
// pada zona waktu SQLite.
import 'package:drift/drift.dart';

import '../../core/utils/format.dart';
import '../business_rules.dart';
import '../database.dart';

// ─── Model ───────────────────────────────────────────────────────────────

/// Total pengeluaran satu bulan (satu batang grafik).
class MonthTotal {
  const MonthTotal(this.month, this.expense);

  /// Awal bulan lokal, mis. `DateTime(2026, 3)`.
  final DateTime month;
  final int expense;

  @override
  bool operator ==(Object other) => other is MonthTotal && other.month == month && other.expense == expense;

  @override
  int get hashCode => Object.hash(month, expense);

  @override
  String toString() => 'MonthTotal(${monthKey(month)}, $expense)';
}

/// Pengeluaran satu kategori di bulan terpilih.
class CategoryStat {
  const CategoryStat({
    required this.category,
    required this.total,
    required this.percent,
    required this.barPercent,
  });

  /// null = pengeluaran tanpa kategori (tampilkan "Tanpa kategori").
  final Category? category;
  final int total;

  /// Persen dari total keluar bulan itu (dibulatkan, 0–100).
  final int percent;

  /// Lebar progress bar relatif kategori terbesar (terbesar = 100).
  final int barPercent;
}

/// Hari dalam minggu dengan rata-rata pengeluaran terbesar.
class SpendiestDay {
  const SpendiestDay({
    required this.weekday,
    required this.total,
    required this.occurrences,
    required this.average,
  });

  /// [DateTime.monday] (1) … [DateTime.sunday] (7).
  final int weekday;

  /// Total keluar di semua hari [weekday] bulan itu.
  final int total;

  /// Banyaknya hari [weekday] yang dihitung di bulan itu.
  final int occurrences;

  /// `total ~/ occurrences` (rata-rata per hari tsb, dibulatkan ke bawah).
  final int average;
}

/// Kategori yang naik paling tajam dibanding bulan sebelumnya.
class CategoryRise {
  const CategoryRise({
    required this.category,
    required this.current,
    required this.previous,
  });

  final Category category;
  final int current;
  final int previous;

  /// Kenaikan nominal (selalu > 0).
  int get increase => current - previous;

  /// Kenaikan % (dibulatkan); null jika bulan lalu 0 (kategori baru muncul).
  int? get percent => percentChange(current, previous);
}

/// Insight otomatis untuk balon Dompi. Field null = insight tidak tersedia.
class StatsInsight {
  const StatsInsight({this.spendiestDay, this.sharpestRise});
  final SpendiestDay? spendiestDay;
  final CategoryRise? sharpestRise;

  bool get isEmpty => spendiestDay == null && sharpestRise == null;
}

/// Semua data layar Statistik untuk satu bulan.
class StatsData {
  const StatsData({
    required this.month,
    required this.expense,
    required this.previousExpense,
    required this.bars,
    required this.categories,
    required this.insight,
  });

  /// Bulan terpilih (awal bulan lokal).
  final DateTime month;

  /// Total keluar bulan terpilih.
  final int expense;

  /// Total keluar bulan sebelumnya.
  final int previousExpense;

  /// 6 batang, urut lama → baru; batang terakhir = [month].
  final List<MonthTotal> bars;

  /// Semua kategori yang ada pengeluarannya, urut terbesar.
  /// UI ambil 3–5 teratas (`categories.take(5)`).
  final List<CategoryStat> categories;

  final StatsInsight insight;

  /// Persen naik/turun vs bulan lalu (dibulatkan); null jika bulan lalu 0
  /// (tidak bisa dibandingkan, tampilkan mis. "bulan pertama").
  int? get deltaPercent => percentChange(expense, previousExpense);

  /// Nilai batang tertinggi (untuk skala grafik); 0 jika semua kosong.
  int get maxBar => bars.fold(0, (m, b) => b.expense > m ? b.expense : m);
}

/// Rentang bulan yang punya transaksi (untuk pemilih tahun/bulan).
class StatsRange {
  const StatsRange({this.first, this.last});

  /// Bulan transaksi paling awal & paling akhir (awal bulan lokal);
  /// null jika belum ada transaksi.
  final DateTime? first;
  final DateTime? last;

  bool get isEmpty => first == null;

  /// Tahun dari [first] s.d. [last] (urut naik).
  List<int> get years => isEmpty ? const [] : [for (var y = first!.year; y <= last!.year; y++) y];

  /// Bulan di tahun [year] yang masuk rentang (urut Jan → Des).
  List<DateTime> monthsOf(int year) {
    if (isEmpty) return const [];
    return [
      for (var m = 1; m <= 12; m++)
        if (!DateTime(year, m).isBefore(first!) && !DateTime(year, m).isAfter(last!)) DateTime(year, m),
    ];
  }

  /// Rentang diperluas supaya memuat [month] (mis. bulan berjalan).
  StatsRange including(DateTime month) {
    final m = startOfMonth(month);
    if (isEmpty) return StatsRange(first: m, last: m);
    return StatsRange(
      first: m.isBefore(first!) ? m : first,
      last: m.isAfter(last!) ? m : last,
    );
  }

  @override
  bool operator ==(Object other) => other is StatsRange && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);
}

// ─── Aturan murni ────────────────────────────────────────────────────────

/// Awal bulan lokal dari [d] (UTC dikonversi ke lokal dulu).
DateTime startOfMonth(DateTime d) {
  d = d.toLocal();
  return DateTime(d.year, d.month);
}

/// Perubahan % dari [previous] ke [current], dibulatkan (setengah menjauhi
/// nol, mis. 12,5% → 13, −12,5% → −13). null jika [previous] ≤ 0 (tidak bisa
/// dibandingkan). Aritmetika int, tanpa double.
int? percentChange(int current, int previous) {
  if (previous <= 0) return null;
  final diff = (current - previous) * 100;
  final q = diff ~/ previous;
  final r = diff.remainder(previous).abs();
  if (r * 2 >= previous) return diff < 0 ? q - 1 : q + 1;
  return q;
}

/// `part / whole` dalam persen, dibulatkan setengah ke atas; 0 jika whole ≤ 0.
int roundedPercent(int part, int whole) {
  if (whole <= 0) return 0;
  return (part * 200 + whole) ~/ (whole * 2);
}

/// Hari paling boros dari total keluar per tanggal ([dailyTotals]: tanggal
/// 1..n → total) di bulan [month].
///
/// Definisi: hari dalam minggu dengan **rata-rata** keluar terbesar, yaitu
/// total keluar di hari itu ÷ banyaknya hari tsb di bulan itu (supaya bulan
/// yang punya 5 Sabtu tidak otomatis menang). Hari yang dihitung: tanggal 1
/// s.d. hari terakhir bulan; untuk bulan berjalan s.d. [today] (atau tanggal
/// transaksi terakhir jika ada yang bertanggal setelah hari ini).
/// Seri: total terbesar, lalu hari paling awal (Senin dulu).
/// null jika tidak ada pengeluaran.
SpendiestDay? pickSpendiestDay(
  DateTime month,
  Map<int, int> dailyTotals, {
  required DateTime today,
}) {
  final m = startOfMonth(month);
  final days = daysInMonth(m);
  final t = today.toLocal();
  final lastWithData = dailyTotals.entries.where((e) => e.value > 0).fold(0, (a, e) => e.key > a ? e.key : a);
  if (lastWithData == 0) return null;

  var lastDay = days;
  if (t.year == m.year && t.month == m.month) {
    lastDay = t.day > lastWithData ? t.day : lastWithData;
  } else if (m.isAfter(t)) {
    lastDay = lastWithData;
  }

  final totals = List<int>.filled(8, 0);
  final counts = List<int>.filled(8, 0);
  for (var d = 1; d <= lastDay; d++) {
    final wd = DateTime(m.year, m.month, d).weekday;
    counts[wd]++;
    totals[wd] += dailyTotals[d] ?? 0;
  }

  SpendiestDay? best;
  for (var wd = DateTime.monday; wd <= DateTime.sunday; wd++) {
    if (totals[wd] <= 0) continue;
    final c = SpendiestDay(
      weekday: wd,
      total: totals[wd],
      occurrences: counts[wd],
      average: totals[wd] ~/ counts[wd],
    );
    if (best == null || c.average > best.average || (c.average == best.average && c.total > best.total)) {
      best = c;
    }
  }
  return best;
}

/// Kategori yang naik paling tajam: kenaikan **nominal** terbesar
/// (current − previous > 0) dibanding bulan lalu. Nominal dipakai (bukan %)
/// supaya kategori kecil (Rp 5rb → Rp 20rb = +300%) tidak mengalahkan
/// kenaikan besar. Kategori baru (bulan lalu 0) ikut dihitung, persennya null.
/// Seri: current terbesar, lalu urutan kategori. null jika tidak ada yang naik.
CategoryRise? pickSharpestRise(Iterable<CategoryRise> candidates) {
  CategoryRise? best;
  for (final c in candidates) {
    if (c.increase <= 0) continue;
    if (best == null ||
        c.increase > best.increase ||
        (c.increase == best.increase && c.current > best.current) ||
        (c.increase == best.increase && c.current == best.current && _catOrder(c.category, best.category) < 0)) {
      best = c;
    }
  }
  return best;
}

int _catOrder(Category a, Category b) {
  final s = a.sortOrder.compareTo(b.sortOrder);
  return s != 0 ? s : a.id.compareTo(b.id);
}

// ─── Kalimat insight (Bahasa Indonesia santai) ───────────────────────────

const _weekdayNames = [
  '',
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

/// Nama hari: 1 → "Senin" … 7 → "Minggu".
String weekdayName(int weekday) => _weekdayNames[weekday];

/// Mis. "Kamu paling boros tiap Sabtu, rata-rata Rp 120.000. Coba kasih
/// jatah harian, yuk!"
String spendiestDayMessage(SpendiestDay d) => 'Kamu paling boros tiap ${weekdayName(d.weekday)}, rata-rata '
    '${rupiah(d.average)}. Coba kasih jatah harian, yuk!';

/// Mis. "Pengeluaran Makan naik 35% (+Rp 300.000) dari bulan lalu. Rem dikit
/// ya!" atau untuk kategori baru: "Ada pengeluaran baru buat Kuota:
/// Rp 50.000 bulan ini."
String sharpestRiseMessage(CategoryRise r) {
  final p = r.percent;
  if (p == null) {
    return 'Ada pengeluaran baru buat ${r.category.name}: '
        '${rupiah(r.current)} bulan ini.';
  }
  return 'Pengeluaran ${r.category.name} naik $p% '
      '(${rupiah(r.increase, sign: true)}) dari bulan lalu. Rem dikit ya!';
}

/// Semua kalimat insight yang tersedia (urut: hari boros, kategori naik).
List<String> statsInsightMessages(StatsInsight i) => [
      if (i.spendiestDay != null) spendiestDayMessage(i.spendiestDay!),
      if (i.sharpestRise != null) sharpestRiseMessage(i.sharpestRise!),
    ];

// ─── Repository ──────────────────────────────────────────────────────────

/// Query statistik (baca saja). Semua agregasi di SQL.
class StatsRepository {
  StatsRepository(this._db);
  final AppDatabase _db;

  /// Jumlah batang grafik.
  static const barMonths = 6;

  /// Pemicu stream: berubah setiap tabel transaksi/kategori berubah.
  Stream<void> _changes() => _db.customSelect('SELECT 1', readsFrom: {_db.transactions, _db.categories}).watch();

  /// Data lengkap layar Statistik untuk [month], realtime.
  /// [today] dipanggil ulang setiap kali data berubah.
  Stream<StatsData> watchStats(DateTime month, {required DateTime Function() today}) =>
      _changes().asyncMap((_) => getStats(month, today: today()));

  /// Versi sekali ambil dari [watchStats].
  Future<StatsData> getStats(DateTime month, {required DateTime today}) async {
    final m = startOfMonth(month);
    final bars = await getMonthlyExpense(m);
    final cats = await _categoryCompare(m);
    final daily = await getDailyExpense(m);

    final expense = bars.last.expense;
    final stats = cats.where((c) => c.current > 0).toList()
      ..sort((a, b) {
        final t = b.current.compareTo(a.current);
        if (t != 0) return t;
        if (a.category == null) return 1;
        if (b.category == null) return -1;
        return _catOrder(a.category!, b.category!);
      });
    final top = stats.isEmpty ? 0 : stats.first.current;

    return StatsData(
      month: m,
      expense: expense,
      previousExpense: bars[bars.length - 2].expense,
      bars: bars,
      categories: [
        for (final c in stats)
          CategoryStat(
            category: c.category,
            total: c.current,
            percent: roundedPercent(c.current, expense),
            barPercent: roundedPercent(c.current, top),
          ),
      ],
      insight: StatsInsight(
        spendiestDay: pickSpendiestDay(m, daily, today: today),
        sharpestRise: pickSharpestRise([
          for (final c in cats)
            if (c.category != null) CategoryRise(category: c.category!, current: c.current, previous: c.previous),
        ]),
      ),
    );
  }

  /// Total keluar per bulan untuk [count] bulan yang berakhir di [month]
  /// (urut lama → baru; bulan kosong = 0), realtime.
  Stream<List<MonthTotal>> watchMonthlyExpense(DateTime month, {int count = barMonths}) =>
      _changes().asyncMap((_) => getMonthlyExpense(month, count: count));

  /// Versi sekali ambil dari [watchMonthlyExpense].
  Future<List<MonthTotal>> getMonthlyExpense(DateTime month, {int count = barMonths}) async {
    final m = startOfMonth(month);
    final bounds = [
      for (var i = 0; i <= count; i++) DateTime(m.year, m.month - count + 1 + i),
    ];
    final sums = await _bucketSums(bounds);
    return [
      for (var i = 0; i < count; i++) MonthTotal(bounds[i], sums[i] ?? 0),
    ];
  }

  /// Total keluar per tanggal (1..n → total) di [month]; tanggal tanpa
  /// pengeluaran tidak ada di map.
  Future<Map<int, int>> getDailyExpense(DateTime month) async {
    final m = startOfMonth(month);
    final bounds = [
      for (var d = 1; d <= daysInMonth(m) + 1; d++) DateTime(m.year, m.month, d),
    ];
    final sums = await _bucketSums(bounds);
    return {for (final e in sums.entries) e.key + 1: e.value};
  }

  /// Rentang bulan transaksi paling awal s.d. paling akhir (semua tipe),
  /// realtime.
  Stream<StatsRange> watchRange() {
    final t = _db.transactions;
    final first = t.date.min();
    final last = t.date.max();
    final q = _db.selectOnly(t)..addColumns([first, last]);
    return q.watchSingle().map((r) {
      final f = r.read(first);
      final l = r.read(last);
      if (f == null || l == null) return const StatsRange();
      return StatsRange(first: startOfMonth(f), last: startOfMonth(l));
    });
  }

  /// SUM(amount) pengeluaran per ember tanggal: ember i = [bounds[i],
  /// bounds[i+1]). Satu query, GROUP BY indeks ember. Ember kosong tidak
  /// ada di map.
  Future<Map<int, int>> _bucketSums(List<DateTime> bounds) async {
    final n = bounds.length - 1;
    final cases = StringBuffer('CASE');
    final vars = <Variable<Object>>[];
    for (var i = 0; i < n - 1; i++) {
      cases.write(' WHEN "date" < ? THEN $i');
      vars.add(Variable<DateTime>(bounds[i + 1]));
    }
    cases.write(' ELSE ${n - 1} END');
    final rows = await _db.customSelect(
      'SELECT $cases AS bucket, SUM(amount) AS total FROM transactions '
      'WHERE type = ? AND "date" >= ? AND "date" < ? GROUP BY bucket',
      variables: [
        ...vars,
        Variable<int>(TxType.expense.index),
        Variable<DateTime>(bounds.first),
        Variable<DateTime>(bounds.last),
      ],
      readsFrom: {_db.transactions},
    ).get();
    return {
      for (final r in rows) r.read<int>('bucket'): r.read<int>('total'),
    };
  }

  /// Total keluar per kategori bulan [m] (current) dan bulan sebelumnya
  /// (previous), satu query. category null = tanpa kategori.
  Future<List<_CatCompare>> _categoryCompare(DateTime m) async {
    final prevStart = DateTime(m.year, m.month - 1);
    final end = DateTime(m.year, m.month + 1);
    final rows = await _db.customSelect(
      'SELECT category_id AS cid, '
      'SUM(CASE WHEN "date" >= ? THEN amount ELSE 0 END) AS cur, '
      'SUM(CASE WHEN "date" < ? THEN amount ELSE 0 END) AS prev '
      'FROM transactions '
      'WHERE type = ? AND "date" >= ? AND "date" < ? GROUP BY category_id',
      variables: [
        Variable<DateTime>(m),
        Variable<DateTime>(m),
        Variable<int>(TxType.expense.index),
        Variable<DateTime>(prevStart),
        Variable<DateTime>(end),
      ],
      readsFrom: {_db.transactions},
    ).get();

    final ids = [
      for (final r in rows)
        if (r.read<int?>('cid') != null) r.read<int>('cid'),
    ];
    final cats = ids.isEmpty
        ? <int, Category>{}
        : {
            for (final c in await (_db.select(_db.categories)..where((c) => c.id.isIn(ids))).get()) c.id: c,
          };
    return [
      for (final r in rows)
        _CatCompare(
          r.read<int?>('cid') == null ? null : cats[r.read<int>('cid')],
          r.read<int>('cur'),
          r.read<int>('prev'),
        ),
    ];
  }
}

class _CatCompare {
  _CatCompare(this.category, this.current, this.previous);
  final Category? category;
  final int current;
  final int previous;
}
