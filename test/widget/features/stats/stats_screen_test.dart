import 'package:flutter/semantics.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/stats_providers.dart';
import 'package:dompetku/features/stats/stats_controller.dart';
import 'package:dompetku/features/stats/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'stats_harness.dart';

Future<ProviderContainer> _pumpStats(WidgetTester tester, [Future<void> Function(ProviderContainer c)? seed]) async {
  final c = await pumpApp(tester, const StatsScreen());
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
  return c;
}

String _total(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('stats-total'))).data!;

Finder _bar(int y, int m) => find.byKey(ValueKey('stats-bar-$y-$m'));

void main() {
  testWidgets('total & chip naik vs bulan lalu, 6 batang, tooltip nominal', (tester) async {
    await _pumpStats(tester, seedSixMonths);
    expect(tester.takeException(), isNull);
    expect(find.text('Keluar Desember'), findsOneWidget);
    expect(_total(tester), 'Rp 3.120.000');
    // (3.120.000 − 2.710.000) / 2.710.000 = 15,1% → 15.
    expect(find.text('15% dari Nov'), findsOneWidget);
    expect(find.byKey(const Key('stats-trend-up')), findsOneWidget);
    for (final m in [7, 8, 9, 10, 11, 12]) {
      expect(_bar(2026, m), findsOneWidget, reason: 'batang $m');
      expectMinTouch(tester, _bar(2026, m));
    }
    expect(find.byTooltip('Desember: Rp 3.120.000'), findsOneWidget);
    expect(find.byTooltip('Juli: Rp 2.600.000'), findsOneWidget);
    // Label nilai ringkas hanya di batang terpilih.
    expect(find.byKey(const Key('stats-bar-tip')), findsOneWidget);
    expect(find.text('3,1jt'), findsOneWidget);
  });

  testWidgets('tap batang mengganti bulan terpilih (chip turun)', (tester) async {
    final c = await _pumpStats(tester, seedSixMonths);
    await tester.tap(_bar(2026, 9));
    await tester.pumpAndSettle();
    expect(c.read(statsMonthProvider), DateTime(2026, 9));
    expect(find.text('Keluar September'), findsOneWidget);
    expect(_total(tester), 'Rp 2.400.000');
    // (2,4 − 2,9) / 2,9 = −17,2% → 17.
    expect(find.text('17% dari Agu'), findsOneWidget);
    expect(find.byKey(const Key('stats-trend-down')), findsOneWidget);
    expect(find.text('2,4jt'), findsOneWidget);
    final sem = tester.getSemantics(_bar(2026, 9));
    expect(sem.label, 'September: Rp 2.400.000');
    expect(sem.hasFlag(SemanticsFlag.isSelected), isTrue);
  });

  testWidgets('tap batang hanya memindah sorotan: 6 batang tetap Jul–Des', (tester) async {
    final c = await _pumpStats(tester, (c) async {
      await seedSixMonths(c);
      await addExpense(c, 1000000, DateTime(2026, 4, 10));
    });
    await tester.tap(_bar(2026, 9));
    await tester.pumpAndSettle();
    expect(c.read(statsMonthProvider), DateTime(2026, 9));
    expect(c.read(statsWindowEndProvider), DateTime(2026, 12));
    for (final m in [7, 8, 9, 10, 11, 12]) {
      expect(_bar(2026, m), findsOneWidget, reason: 'batang $m tetap');
    }
    expect(_bar(2026, 4), findsNothing);
    expect(tester.getSemantics(_bar(2026, 9)).hasFlag(SemanticsFlag.isSelected), isTrue);
    expect(tester.getSemantics(_bar(2026, 12)).hasFlag(SemanticsFlag.isSelected), isFalse);
    expect(find.text('Keluar September'), findsOneWidget);
    expect(_total(tester), 'Rp 2.400.000');
    // Tap batang paling kiri juga tidak menggeser jendela.
    await tester.tap(_bar(2026, 7));
    await tester.pumpAndSettle();
    expect(_bar(2026, 12), findsOneWidget);
    expect(_total(tester), 'Rp 2.600.000');
  });

  testWidgets('pilih bulan di luar jendela lewat chip → jendela bergeser', (tester) async {
    final c = await _pumpStats(tester, (c) async {
      await seedSixMonths(c);
      await addExpense(c, 1000000, DateTime(2026, 4, 10));
    });
    final chip = find.descendant(of: find.byKey(const Key('stats-months')), matching: find.text('Apr'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(c.read(statsWindowEndProvider), DateTime(2026, 4));
    for (final m in [11, 12, 1, 2, 3, 4]) {
      expect(_bar(m >= 11 ? 2025 : 2026, m), findsOneWidget, reason: 'batang $m');
    }
    expect(_bar(2026, 12), findsNothing);
    expect(tester.getSemantics(_bar(2026, 4)).hasFlag(SemanticsFlag.isSelected), isTrue);
    expect(_total(tester), 'Rp 1.000.000');
  });

  testWidgets('pilih bulan lewat chip', (tester) async {
    await _pumpStats(tester, seedSixMonths);
    final chip = find.descendant(of: find.byKey(const Key('stats-months')), matching: find.text('Jul'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('Keluar Juli'), findsOneWidget);
    expect(_total(tester), 'Rp 2.600.000');
    // Juli = bulan transaksi pertama.
    expect(find.text('periode pertama'), findsOneWidget);
  });

  testWidgets('pilih tahun lewat chip tahun → bulan yang sama di tahun itu', (tester) async {
    final c = await _pumpStats(tester, (c) async {
      await seedSixMonths(c);
      await addExpense(c, 500000, DateTime(2025, 12, 20));
    });
    await tester.tap(find.byKey(const Key('stats-year')));
    await tester.pumpAndSettle();
    expect(find.text('Pilih tahun'), findsOneWidget);
    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();
    expect(c.read(statsMonthProvider), DateTime(2025, 12));
    expect(find.text('Keluar Desember'), findsOneWidget);
    expect(_total(tester), 'Rp 500.000');
    expect(find.descendant(of: find.byKey(const Key('stats-year')), matching: find.text('2025')), findsOneWidget);
  });

  testWidgets('kategori teratas maks 5, urut terbesar, insight tampil', (tester) async {
    await _pumpStats(tester, seedSixMonths);
    final names = ['Makan', 'Kos', 'Transport', 'Kuota', 'Nongkrong'];
    final ys = [for (final n in names) tester.getTopLeft(find.byKey(Key('stats-cat-$n'))).dy];
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i], greaterThan(ys[i - 1]), reason: names[i]);
    }
    expect(find.byKey(const Key('stats-cat-Belanja')), findsNothing);
    expect(find.text('Rp 1.150.000'), findsOneWidget);
    final top = tester.widget<BrutalProgress>(
        find.descendant(of: find.byKey(const Key('stats-cat-Makan')), matching: find.byType(BrutalProgress)));
    expect(top.value, 1.0);
    await tester.scrollUntilVisible(find.byKey(const Key('stats-insight')), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('paling boros tiap Sabtu'), findsOneWidget);
  });

  testWidgets('keadaan kosong: Rp 0, tanpa chip, Dompi ajak catat', (tester) async {
    await _pumpStats(tester);
    expect(tester.takeException(), isNull);
    expect(_total(tester), 'Rp 0');
    expect(find.byKey(const Key('stats-delta')), findsNothing);
    expect(find.byKey(const Key('stats-empty')), findsOneWidget);
    expect(find.byKey(const Key('stats-chart')), findsNothing);
    expect(find.text('Catat pengeluaran'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
  });

  testWidgets('tanpa tombol bersarang', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpStats(tester, (c) async {
      await seedSixMonths(c);
      await addExpense(c, 500000, DateTime(2025, 12, 20));
    });
    expectNoNestedButtons(tester);
    handle.dispose();
  });

  group('controller', () {
    setUpAll(() async => initializeDateFormatting('id'));

    StatsData data(DateTime m, int expense, int prev) => StatsData(
          month: m,
          expense: expense,
          previousExpense: prev,
          bars: const [],
          categories: const [],
          insight: const StatsInsight(),
        );

    test('statsDelta', () {
      final m = DateTime(2026, 1);
      expect(statsDelta(data(m, 120, 100), firstMonth: false), (label: '20% dari Des', trend: 1));
      expect(statsDelta(data(m, 80, 100), firstMonth: false), (label: '20% dari Des', trend: -1));
      expect(statsDelta(data(m, 100, 100), firstMonth: false)?.label, 'sama kayak Des');
      expect(statsDelta(data(m, 100, 0), firstMonth: true)?.label, 'periode pertama');
      expect(statsDelta(data(m, 100, 0), firstMonth: false), isNull);
      expect(statsDelta(data(m, 0, 0), firstMonth: true), isNull);
    });

    test('statsWindowEnd: geser hanya kalau di luar 6 batang', () {
      final dec = DateTime(2026, 12);
      expect(statsWindowEnd(DateTime(2026, 9), null), DateTime(2026, 9));
      expect(statsWindowEnd(DateTime(2026, 7), dec), dec);
      expect(statsWindowEnd(DateTime(2026, 6), dec), DateTime(2026, 6));
      expect(statsWindowEnd(DateTime(2027, 1), dec), DateTime(2027, 1));
    });

    test('monthForYear', () {
      final r = StatsRange(first: DateTime(2025, 6), last: DateTime(2026, 3));
      expect(monthForYear(2025, DateTime(2026, 2), r), DateTime(2025, 6));
      expect(monthForYear(2025, DateTime(2026, 8), r), DateTime(2025, 8));
      expect(monthForYear(2026, DateTime(2025, 11), r), DateTime(2026, 3));
      expect(monthForYear(2024, DateTime(2025, 7), r), DateTime(2025, 7));
    });

    test('statsInsightText cadangan', () {
      expect(statsInsightText(data(DateTime(2026, 5), 0, 0)), contains('Mei belum ada pengeluaran'));
      expect(statsInsightText(data(DateTime(2026, 5), 10, 0)), contains('Lanjut catat'));
    });
  });
}
