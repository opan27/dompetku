// T-20 — Aturan murni Statistik: delta %, persen, pemilihan insight, kalimat.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/stats_providers.dart';
import 'package:flutter_test/flutter_test.dart';

Category cat(int id, String name, {int sortOrder = 0}) =>
    Category(id: id, name: name, type: TxType.expense, icon: 'food', color: '#FFFFFF', sortOrder: sortOrder);

void main() {
  group('percentChange', () {
    test('dibulatkan setengah menjauhi nol', () {
      expect(percentChange(125, 100), 25);
      expect(percentChange(1125, 1000), 13); // 12,5
      expect(percentChange(1124, 1000), 12);
      expect(percentChange(875, 1000), -13); // −12,5
      expect(percentChange(876, 1000), -12);
      expect(percentChange(100, 100), 0);
      expect(percentChange(0, 100), -100);
      expect(percentChange(300, 100), 200);
    });

    test('bulan lalu 0 → null', () {
      expect(percentChange(100, 0), isNull);
      expect(percentChange(0, 0), isNull);
    });
  });

  test('roundedPercent', () {
    expect(roundedPercent(1, 3), 33);
    expect(roundedPercent(2, 3), 67);
    expect(roundedPercent(1, 8), 13); // 12,5 → 13
    expect(roundedPercent(5, 0), 0);
  });

  group('pickSpendiestDay', () {
    final today = DateTime(2026, 4, 10);

    test('seri rata-rata → total terbesar, lalu Senin dulu', () {
      // Maret 2026: Senin 5×, Sabtu 4×.
      // Senin 2 → 200rb/5 = 40rb; Sabtu 7 → 160rb/4 = 40rb → seri, Senin
      // total lebih besar.
      final d = pickSpendiestDay(DateTime(2026, 3), {2: 200000, 7: 160000}, today: today)!;
      expect(d.weekday, DateTime.monday);

      // Rabu (4) & Kamis (5) sama persis (4× masing-masing) → Rabu.
      final e = pickSpendiestDay(DateTime(2026, 3), {4: 1000, 5: 1000}, today: today)!;
      expect(e.weekday, DateTime.wednesday);
    });

    test('transaksi setelah hari ini di bulan berjalan tetap dihitung', () {
      // Hari ini 3 Mar, ada pengeluaran bertanggal 7 Mar (Sabtu).
      final d = pickSpendiestDay(DateTime(2026, 3), {7: 50000}, today: DateTime(2026, 3, 3))!;
      expect(d.weekday, DateTime.saturday);
      expect(d.occurrences, 1);
    });

    test('kosong → null', () {
      expect(pickSpendiestDay(DateTime(2026, 3), {}, today: today), isNull);
    });
  });

  test('pickSharpestRise: seri kenaikan → current terbesar → urutan', () {
    final a = CategoryRise(category: cat(1, 'A'), current: 300, previous: 200);
    final b = CategoryRise(category: cat(2, 'B'), current: 100, previous: 0);
    expect(pickSharpestRise([b, a])!.category.name, 'A');
    final c = CategoryRise(category: cat(3, 'C', sortOrder: -1), current: 300, previous: 200);
    expect(pickSharpestRise([a, c])!.category.name, 'C');
    expect(
        pickSharpestRise([
          CategoryRise(category: cat(1, 'A'), current: 1, previous: 5),
        ]),
        isNull);
  });

  test('kalimat insight memakai rupiah() dan nama hari Indonesia', () {
    const d = SpendiestDay(weekday: 6, total: 400000, occurrences: 4, average: 100000);
    expect(
        spendiestDayMessage(d),
        'Kamu paling boros tiap Sabtu, rata-rata Rp 100.000. '
        'Coba kasih jatah harian, yuk!');
    final r = CategoryRise(category: cat(1, 'Makan'), current: 400000, previous: 300000);
    expect(
        sharpestRiseMessage(r),
        'Pengeluaran Makan naik 33% (+Rp 100.000) dari bulan lalu. '
        'Rem dikit ya!');
    final n = CategoryRise(category: cat(4, 'Kuota'), current: 50000, previous: 0);
    expect(sharpestRiseMessage(n), 'Ada pengeluaran baru buat Kuota: Rp 50.000 bulan ini.');
    expect(statsInsightMessages(StatsInsight(spendiestDay: d, sharpestRise: r)), hasLength(2));
    expect(statsInsightMessages(const StatsInsight()), isEmpty);
    expect(weekdayName(DateTime.sunday), 'Minggu');
  });
}
