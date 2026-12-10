// Periode budget (PRD §5 "Periode budget"): resolver murni, 3 mode.
import 'package:dompetku/data/budget_period.dart';
import 'package:dompetku/data/business_rules.dart' show monthKey;
import 'package:flutter_test/flutter_test.dart';

DateTime d(int y, int m, int day) => DateTime(y, m, day);

BudgetPeriodResolver fixed(int day, DateTime today) =>
    BudgetPeriodResolver(settings: BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: day), today: today);

BudgetPeriodResolver lastWd(DateTime today) =>
    BudgetPeriodResolver(settings: const BudgetPeriodSettings(mode: BudgetPeriodMode.lastWorkday), today: today);

BudgetPeriodResolver salary(DateTime today, [List<DateTime> gaji = const []]) =>
    BudgetPeriodResolver(salaryDates: gaji, today: today);

void expectPeriod(BudgetPeriod p, DateTime start, DateTime end, String key, {bool estimate = false}) {
  expect(p.start, start, reason: 'start $p');
  expect(p.end, end, reason: 'end $p');
  expect(p.monthKey, key, reason: 'key $p');
  expect(p.endIsEstimate, estimate, reason: 'estimate $p');
}

void main() {
  group('pengaturan', () {
    test('default = gaji, tgl 1; tanggal dijepit 1–28', () {
      expect(BudgetPeriodSettings.defaults.mode, BudgetPeriodMode.salary);
      expect(const BudgetPeriodSettings(day: 0).day, 1);
      expect(const BudgetPeriodSettings(day: 31).day, 28);
      expect(const BudgetPeriodSettings(day: 5), const BudgetPeriodSettings(day: 5));
    });
  });

  group('hari kerja terakhir', () {
    test('Sabtu/Minggu mundur ke Jumat, hari kerja tetap', () {
      expect(lastWorkdayOfMonth(d(2026, 10, 1)), d(2026, 10, 30)); // 31 Okt Sabtu
      expect(lastWorkdayOfMonth(d(2026, 5, 1)), d(2026, 5, 29)); // 31 Mei Minggu
      expect(lastWorkdayOfMonth(d(2026, 11, 1)), d(2026, 11, 30)); // Senin
      expect(lastWorkdayOfMonth(d(2026, 12, 1)), d(2026, 12, 31)); // Kamis
      expect(lastWorkdayOfMonth(d(2027, 2, 1)), d(2027, 2, 26)); // 28 Feb Minggu
      expect(lastWorkdayOfMonth(d(2028, 2, 1)), d(2028, 2, 29)); // kabisat, Selasa
    });
  });

  group('mode tanggal tetap', () {
    test('D=1 = bulan kalender, termasuk Feb kabisat', () {
      final r = fixed(1, d(2026, 12, 10));
      expectPeriod(r.current, d(2026, 12, 1), d(2026, 12, 31), '2026-12');
      expectPeriod(r.periodContaining(d(2028, 2, 29)), d(2028, 2, 1), d(2028, 2, 29), '2028-02');
      expectPeriod(r.periodContaining(d(2026, 2, 28)), d(2026, 2, 1), d(2026, 2, 28), '2026-02');
    });

    test('D=10: sebelum tgl 10 masih periode lalu', () {
      final r = fixed(10, d(2026, 12, 9));
      expectPeriod(r.current, d(2026, 11, 10), d(2026, 12, 9), '2026-11');
      expectPeriod(r.periodContaining(d(2026, 12, 10)), d(2026, 12, 10), d(2027, 1, 9), '2026-12');
    });

    test('D=25: bulan kunci = bulan berikutnya, lintas tahun', () {
      final r = fixed(25, d(2026, 12, 10));
      expectPeriod(r.current, d(2026, 11, 25), d(2026, 12, 24), '2026-12');
      expectPeriod(r.periodContaining(d(2026, 12, 25)), d(2026, 12, 25), d(2027, 1, 24), '2027-01');
    });

    test('D=28 di Februari & kabisat', () {
      final r = fixed(28, d(2026, 3, 1));
      expectPeriod(r.periodForMonthKey('2026-03'), d(2026, 2, 28), d(2026, 3, 27), '2026-03');
      expectPeriod(r.periodForMonthKey('2026-02'), d(2026, 1, 28), d(2026, 2, 27), '2026-02');
      expectPeriod(r.periodForMonthKey('2028-03'), d(2028, 2, 28), d(2028, 3, 27), '2028-03');
    });
  });

  group('mode akhir bulan (hari kerja terakhir)', () {
    test('mulai hari kerja terakhir bulan lalu, akhir sehari sebelum HKT bulan ini', () {
      final r = lastWd(d(2026, 12, 10));
      expectPeriod(r.current, d(2026, 11, 30), d(2026, 12, 30), '2026-12');
      expect(r.current.label, 'Periode 30 Nov – 30 Des');
    });

    test('Sabtu → Jumat: 31 Okt 2026 Sabtu, periode Nov mulai Jumat 30 Okt', () {
      final r = lastWd(d(2026, 11, 5));
      expectPeriod(r.current, d(2026, 10, 30), d(2026, 11, 29), '2026-11');
      expectPeriod(r.periodContaining(d(2026, 10, 29)), d(2026, 9, 30), d(2026, 10, 29), '2026-10');
    });

    test('Minggu → Jumat & pergantian tahun', () {
      final r = lastWd(d(2026, 12, 31));
      // 31 Des Kamis = HKT → periode Jan 2027 mulai hari ini.
      expectPeriod(r.current, d(2026, 12, 31), d(2027, 1, 28), '2027-01');
      // 28 Feb 2027 Minggu → HKT Jumat 26 Feb.
      expectPeriod(r.periodForMonthKey('2027-02'), d(2027, 1, 29), d(2027, 2, 25), '2027-02');
      expectPeriod(r.periodForMonthKey('2027-03'), d(2027, 2, 26), d(2027, 3, 30), '2027-03');
    });

    test('Feb kabisat 2028', () {
      final r = lastWd(d(2028, 2, 10));
      expectPeriod(r.current, d(2028, 1, 31), d(2028, 2, 28), '2028-02');
      expectPeriod(r.next(r.current), d(2028, 2, 29), d(2028, 3, 30), '2028-03');
    });
  });

  group('mode gaji (default)', () {
    test('gaji 28 Nov: "Periode 28 Nov – 30 Des", akhir perkiraan', () {
      final r = salary(d(2026, 12, 10), [d(2026, 10, 30), d(2026, 11, 28)]);
      expectPeriod(r.current, d(2026, 11, 28), d(2026, 12, 30), '2026-12', estimate: true);
      expect(r.current.label, 'Periode 28 Nov – 30 Des');
      expect(r.current.labelFor(d(2026, 12, 10), markEstimate: true), 'Periode 28 Nov – ±30 Des');
      // Periode lalu akhirnya pasti (gaji berikutnya sudah tercatat).
      expectPeriod(r.previous(r.current), d(2026, 10, 30), d(2026, 11, 27), '2026-11');
    });

    test('gaji tgl 25 vs tgl 2 (telat)', () {
      expectPeriod(salary(d(2026, 12, 10), [d(2026, 11, 25)]).current, d(2026, 11, 25), d(2026, 12, 30), '2026-12',
          estimate: true);
      final late = salary(d(2026, 12, 10), [d(2026, 10, 30), d(2026, 12, 2)]);
      expectPeriod(late.current, d(2026, 12, 2), d(2026, 12, 30), '2026-12', estimate: true);
      expectPeriod(late.periodContaining(d(2026, 12, 1)), d(2026, 10, 30), d(2026, 12, 1), '2026-11');
    });

    test('dua transaksi Gaji dalam rentang → ambil yang pertama', () {
      final r = salary(d(2026, 12, 10), [d(2026, 12, 1), d(2026, 11, 26)]);
      expect(r.current.start, d(2026, 11, 26));
    });

    test('gaji di luar 25 M−1 s.d. 3 M diabaikan', () {
      final r = salary(d(2026, 12, 10), [d(2026, 11, 20), d(2026, 12, 4)]);
      expectPeriod(r.current, d(2026, 12, 1), d(2026, 12, 30), '2026-12', estimate: true);
    });

    test('tgl 1–3 belum gajian: periode lama berlanjut, akhir ≥ hari ini', () {
      final gaji = [d(2026, 10, 30)];
      final r2 = salary(d(2026, 12, 2), gaji);
      expectPeriod(r2.current, d(2026, 10, 30), d(2026, 12, 2), '2026-11', estimate: true);
      expect(r2.current.remainingDays(d(2026, 12, 2)), 1);
      final r3 = salary(d(2026, 12, 3), gaji);
      expectPeriod(r3.current, d(2026, 10, 30), d(2026, 12, 3), '2026-11', estimate: true);
      // Gaji masuk tgl 3 → periode baru mulai tgl 3, periode lama pasti berakhir tgl 2.
      final paid = salary(d(2026, 12, 3), [...gaji, d(2026, 12, 3)]);
      expectPeriod(paid.current, d(2026, 12, 3), d(2026, 12, 30), '2026-12', estimate: true);
      expectPeriod(paid.previous(paid.current), d(2026, 10, 30), d(2026, 12, 2), '2026-11');
    });

    test('lewat tgl 3 tanpa gaji → cadangan mulai tgl 1', () {
      final r = salary(d(2026, 12, 4), [d(2026, 10, 30)]);
      expectPeriod(r.current, d(2026, 12, 1), d(2026, 12, 30), '2026-12', estimate: true);
      expectPeriod(r.previous(r.current), d(2026, 10, 30), d(2026, 11, 30), '2026-11');
    });

    test('25–akhir bulan sebelum gajian: periode lalu masih jalan', () {
      final gaji = [d(2026, 10, 30)];
      // HKT Nov = Senin 30 Nov → perkiraan akhir 29 Nov.
      expectPeriod(salary(d(2026, 11, 27), gaji).current, d(2026, 10, 30), d(2026, 11, 29), '2026-11',
          estimate: true);
      // Lewat HKT tanpa gaji: akhir mundur ke hari ini (tidak pernah di belakang hari ini).
      expectPeriod(salary(d(2026, 12, 1), gaji).current, d(2026, 10, 30), d(2026, 12, 1), '2026-11',
          estimate: true);
      final paid = salary(d(2026, 11, 27), [...gaji, d(2026, 11, 27)]);
      expectPeriod(paid.current, d(2026, 11, 27), d(2026, 12, 30), '2026-12', estimate: true);
    });

    test('tidak ada gaji sama sekali → semua periode mulai tgl 1', () {
      final r = salary(d(2026, 12, 10));
      expectPeriod(r.current, d(2026, 12, 1), d(2026, 12, 30), '2026-12', estimate: true);
      expectPeriod(r.previous(r.current), d(2026, 11, 1), d(2026, 11, 30), '2026-11');
      expectPeriod(r.periodForMonthKey('2026-02'), d(2026, 2, 1), d(2026, 2, 28), '2026-02');
    });

    test('pergantian tahun: gaji 26 Des → periode Jan 2027', () {
      final r = salary(d(2027, 1, 5), [d(2026, 12, 26)]);
      // HKT Jan 2027 = Jumat 29 Jan → perkiraan akhir 28 Jan.
      expectPeriod(r.current, d(2026, 12, 26), d(2027, 1, 28), '2027-01', estimate: true);
      expect(r.current.labelFor(d(2027, 1, 5)), 'Periode 26 Des – 28 Jan');
    });

    test('Februari: gaji Jumat 27 Feb 2026 → periode Mar', () {
      final r = salary(d(2026, 3, 10), [d(2026, 1, 30), d(2026, 2, 27)]);
      expectPeriod(r.current, d(2026, 2, 27), d(2026, 3, 30), '2026-03', estimate: true);
      expectPeriod(r.previous(r.current), d(2026, 1, 30), d(2026, 2, 26), '2026-02');
    });

    test('periode depan: mulai & akhir perkiraan dari HKT', () {
      final r = salary(d(2026, 12, 10), [d(2026, 11, 28)]);
      final n = r.next(r.current);
      expectPeriod(n, d(2026, 12, 31), d(2027, 1, 28), '2027-01', estimate: true);
      expect(n.startIsEstimate, isTrue);
      expect(r.current.startIsEstimate, isFalse);
    });

    test('jam & UTC dinormalisasi ke hari lokal', () {
      final r = salary(DateTime(2026, 12, 10, 23, 59), [DateTime(2026, 11, 28, 7, 30)]);
      expect(r.current.start, d(2026, 11, 28));
      expect(r.periodContaining(DateTime(2026, 11, 28, 0, 0, 1)).monthKey, '2026-12');
      expect(r.periodContaining(DateTime(2026, 11, 27, 23, 59)).monthKey, '2026-11');
    });
  });

  group('sifat umum semua mode', () {
    final resolvers = <String, BudgetPeriodResolver>{
      for (final day in [1, 10, 13, 14, 15, 16, 17, 25, 28]) 'tetap $day': fixed(day, d(2027, 6, 1)),
      'akhir bulan': lastWd(d(2027, 6, 1)),
      'gaji': salary(d(2027, 6, 1), [d(2025, 12, 24), d(2026, 1, 30), d(2026, 2, 2), d(2026, 3, 27), d(2026, 5, 25)]),
    };
    for (final e in resolvers.entries) {
      test('${e.key}: tiap hari 2025–2028 masuk tepat satu periode, bersambung, kunci berurutan', () {
        final r = e.value;
        var p = r.periodContaining(d(2025, 1, 1));
        for (var day = d(2025, 1, 1); day.isBefore(d(2028, 12, 31)); day = DateTime(day.year, day.month, day.day + 1)) {
          if (!p.contains(day)) {
            final n = r.next(p);
            expect(n.start, p.endExclusive, reason: '$p → $n');
            final km = p.month;
            expect(n.monthKey, monthKey(DateTime(km.year, km.month + 1)));
            expect(r.previous(n), p);
            p = n;
          }
          expect(p.contains(day), isTrue, reason: '$day di $p');
          expect(r.periodContaining(day), p);
          expect(p.lengthDays, inInclusiveRange(20, 40));
        }
      });
    }

    test('bulan kunci = bulan dari mulai + 15 hari (gaji, akhir bulan, tetap ≤ 13)', () {
      for (final r in [resolvers['gaji']!, resolvers['akhir bulan']!, resolvers['tetap 13']!, resolvers['tetap 25']!]) {
        for (var i = 0; i < 36; i++) {
          final p = r.periodForMonth(DateTime(2025, 1 + i));
          expect(p.monthKey, monthKey(DateTime(p.start.year, p.start.month, p.start.day + 15)), reason: '$p');
        }
      }
    });
  });

  group('label & sisa hari', () {
    test('tahun hanya untuk periode yang tidak menyentuh tahun acuan', () {
      final r = fixed(1, d(2026, 12, 10));
      final old = r.periodForMonthKey('2025-03');
      expect(old.label, 'Periode 1 Mar – 31 Mar');
      expect(old.labelFor(d(2026, 12, 10)), 'Periode 1 Mar – 31 Mar 2025');
      final cross = fixed(25, d(2026, 12, 10)).periodForMonthKey('2025-01');
      expect(cross.labelFor(d(2026, 12, 10)), 'Periode 25 Des 2024 – 24 Jan 2025');
      expect(cross.labelFor(d(2025, 1, 10)), 'Periode 25 Des – 24 Jan');
      // Tanpa perkiraan, markEstimate tidak menambah "±".
      expect(old.labelFor(d(2025, 3, 1), markEstimate: true), 'Periode 1 Mar – 31 Mar');
    });

    test('sisa hari termasuk hari ini; lampau 0; depan seluruh hari', () {
      final p = salary(d(2026, 12, 10), [d(2026, 11, 25)]).current; // 25 Nov – 30 Des
      expect(p.lengthDays, 36);
      expect(p.remainingDays(d(2026, 12, 10)), 21);
      expect(p.remainingDays(d(2026, 12, 30)), 1);
      expect(p.remainingDays(d(2026, 12, 31)), 0);
      expect(p.remainingDays(d(2026, 11, 1)), 36);
    });

    test('sisa per hari: floor, minimum 0', () {
      final p = salary(d(2026, 12, 10), [d(2026, 11, 25)]).current;
      expect(periodDailyAllowance(limit: 300000, spent: 0, period: p, today: d(2026, 12, 10)), 14285);
      expect(periodDailyAllowance(limit: 300000, spent: 300000, period: p, today: d(2026, 12, 10)), 0);
      expect(periodDailyAllowance(limit: 300000, spent: 400000, period: p, today: d(2026, 12, 10)), 0);
      expect(periodDailyAllowance(limit: 300000, spent: 0, period: p, today: d(2027, 1, 2)), 0);
      expect(periodDailyAllowance(limit: 300000, spent: 100000, period: p, today: d(2026, 12, 30)), 200000);
    });
  });
}
