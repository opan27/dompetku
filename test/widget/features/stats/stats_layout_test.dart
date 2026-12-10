// Statistik di HP kecil & besar dengan status bar, gesture bar, teks sistem
// 1.15: tanpa overflow, tidak ada yang terpotong/ketutup nav bawah, data kosong
// maupun data berisi (nominal besar, nama kategori panjang).
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'stats_harness.dart';

const _top = 24.0, _gesture = 48.0;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Nominal besar + nama kategori panjang (30 huruf) di semua 6 bulan.
Future<void> _seedBig(ProviderContainer c) async {
  final id = await c.read(categoryRepositoryProvider).add(
        name: 'Cicilan motor kesayangan bulan',
        type: TxType.expense,
        icon: 'bill',
        color: '#FFD1E1',
      );
  for (var m = 7; m <= 12; m++) {
    await addExpense(c, 12345678901 - m * 1000000, DateTime(2026, m, 5), categoryId: id);
    await addExpense(c, 987654321, DateTime(2026, m, 6));
  }
  await addExpense(c, 5000, DateTime(2026, 12, 7), categoryId: null);
}

Rect _rect(WidgetTester tester, Finder f) => tester.getRect(f);

/// Rect [inner] (+ bayangan [shadow]) ada di dalam [outer].
void _inside(Rect inner, Rect outer, String why, {double shadow = 0}) {
  expect(inner.left, greaterThanOrEqualTo(outer.left - 0.5), reason: '$why kiri');
  expect(inner.top, greaterThanOrEqualTo(outer.top - 0.5), reason: '$why atas');
  expect(inner.right + shadow, lessThanOrEqualTo(outer.right + 0.5), reason: '$why kanan');
  expect(inner.bottom + shadow, lessThanOrEqualTo(outer.bottom + 0.5), reason: '$why bawah');
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    for (final full in [false, true]) {
      testWidgets('$name ${full ? 'data besar' : 'kosong'}: muat, tidak terpotong / ketutup nav', (tester) async {
        _systemBars(tester);
        final c = await pumpRouterApp(tester, initialLocation: AppRoutes.stats, size: size);
        if (full) await _seedBig(c);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final screen = Offset.zero & size;
        final navTop = _rect(tester, find.byType(BrutalBottomNav)).top;
        // Judul di bawah status bar, kartu + bayangan di dalam layar.
        expect(_rect(tester, find.text('Statistik').first).top, greaterThanOrEqualTo(_top));
        final summary = _rect(tester, find.byKey(const Key('stats-summary')));
        _inside(summary, screen, 'ringkasan', shadow: AppShadow.lPlus);
        _inside(_rect(tester, find.byKey(const Key('stats-total'))), summary, 'total');
        _inside(_rect(tester, find.byKey(const Key('stats-year'))), screen, 'chip tahun', shadow: AppShadow.m);

        final list = find.byKey(const Key('stats-list'));
        expect(_rect(tester, list).bottom, lessThanOrEqualTo(navTop + 0.5), reason: 'list ketutup nav');

        final scroll = find.descendant(of: list, matching: find.byType(Scrollable)).first;
        Future<void> reveal(Finder f) async {
          await tester.scrollUntilVisible(f, 100, scrollable: scroll);
          await tester.pumpAndSettle();
        }

        if (full) {
          await reveal(find.byKey(const Key('stats-chart')));
          final chart = _rect(tester, find.byKey(const Key('stats-chart')));
          _inside(chart, screen, 'grafik', shadow: AppShadow.lPlus);
          // Label nilai & batang (+ bayangan batang terpilih) di dalam kartu.
          _inside(_rect(tester, find.byKey(const Key('stats-bar-tip'))), chart, 'label nilai');
          for (var m = 7; m <= 12; m++) {
            final bar = find.byKey(ValueKey('stats-bar-2026-$m'));
            expectMinTouch(tester, bar);
            _inside(_rect(tester, bar), chart, 'batang $m');
          }
          // Nama panjang dipotong elipsis, nominal tetap utuh di baris.
          await reveal(find.byKey(const Key('stats-cat-Tanpa kategori')));
          final cat = _rect(tester, find.byKey(const Key('stats-cat-Cicilan motor kesayangan bulan')));
          _inside(cat, screen, 'kategori');
          expect(find.byKey(const Key('stats-cat-Tanpa kategori')), findsOneWidget);
        }

        // Gulir ke paling bawah: isi terakhir terlihat di atas nav.
        final state = tester.state<ScrollableState>(scroll);
        state.position.jumpTo(state.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final last = full ? find.byKey(const Key('stats-insight')) : find.text('Catat pengeluaran');
        final r = _rect(tester, last);
        expect(r.bottom + AppShadow.lPlus, lessThanOrEqualTo(navTop), reason: 'paling bawah ketutup nav');
        expect(r.right + AppShadow.lPlus, lessThanOrEqualTo(size.width));
      });
    }

    testWidgets('$name chip bulan: padding 24, ada gradasi, bulan terpilih terlihat', (tester) async {
      _systemBars(tester);
      final c = await pumpRouterApp(tester, initialLocation: AppRoutes.stats, size: size);
      await addExpense(c, 10000, DateTime(2026, 1, 3));
      await tester.pumpAndSettle();
      final row = _rect(tester, find.byKey(const Key('stats-months')));
      // Desember terpilih (bulan berjalan) digeser terlihat penuh.
      final dec = _rect(tester, find.descendant(of: find.byKey(const Key('stats-months')), matching: find.text('Des')));
      expect(dec.right, lessThanOrEqualTo(row.right - AppSpace.screenH + 0.5));
      expect(dec.left, greaterThanOrEqualTo(row.left));
      final left = tester.widget<AnimatedOpacity>(find.byKey(const Key('scroll-fade-left')));
      expect(left.opacity, 1, reason: 'masih ada bulan di kiri');
      // Geser ke awal: Jan sejajar konten (24), gradasi kiri hilang.
      await tester.drag(find.byKey(const Key('stats-months')), const Offset(2000, 0));
      await tester.pumpAndSettle();
      final jan = _rect(tester, find.descendant(of: find.byKey(const Key('stats-months')), matching: find.text('Jan')));
      expect(jan.left, greaterThanOrEqualTo(AppSpace.screenH));
      expect(tester.widget<AnimatedOpacity>(find.byKey(const Key('scroll-fade-left'))).opacity, 0);
      expect(tester.widget<AnimatedOpacity>(find.byKey(const Key('scroll-fade-right'))).opacity, 1);
    });
  }

  testWidgets('kosong: tombol Catat pengeluaran membuka Catat', (tester) async {
    await pumpRouterApp(tester, initialLocation: AppRoutes.stats);
    await tester.tap(find.text('Catat pengeluaran'));
    await tester.pumpAndSettle();
    expect(find.text('Simpan'), findsOneWidget);
  });
}
