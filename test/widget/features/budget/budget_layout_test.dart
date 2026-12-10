// Layar Budget & Target di HP kecil & besar, teks sistem 1.15, status bar &
// gesture bar: tanpa overflow, konten paling bawah tidak ketutup nav bawah,
// tombol utama sheet tetap terlihat.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/budget_providers.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/features/budget/widgets/budget_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'budget_test_utils.dart';

const _top = 24.0, _gesture = 48.0;

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

const _longName = 'Nongkrong bareng temen kantor'; // 30 huruf = batas nama kategori
const _huge = 99999999999; // 11 digit = batas nominal

/// Kategori bernama panjang + nominal raksasa + jebol.
Future<void> _seedBigBudget(ProviderContainer c) async {
  final id = await c
      .read(categoryRepositoryProvider)
      .add(name: _longName, type: TxType.expense, icon: 'coffee', color: '#FFD1E1');
  await limit(c, id, 50000000000);
  await spend(c, id, _huge);
  await limit(c, makanId, _huge);
  await spend(c, makanId, 85000000000);
  await limit(c, transportId, 600000);
  await limit(c, nongkrongId, 300000, month: lastMonth);
}

Future<void> _seedBigGoals(ProviderContainer c) async {
  final a =
      await addGoal(c, 'Rumah impian di pinggir pantai buat pensiun nanti', _huge, deadline: DateTime(2026, 11, 1));
  await c.read(goalRepositoryProvider).addDeposit(a, 12345678901);
  final b = await addGoal(c, 'Sepatu', 750000, deadline: DateTime(2027, 3, 1));
  await c.read(goalRepositoryProvider).addDeposit(b, 750000);
  await addGoal(c, 'Liburan Bali', 5000000);
}

Future<ProviderContainer> _pump(
    WidgetTester tester, Size size, String location, Future<void> Function(ProviderContainer c)? seed) async {
  _systemBars(tester);
  final c = await pumpRouterApp(tester, initialLocation: location, size: size);
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
  return c;
}

/// Tidak ada overflow, judul di bawah status bar, isi bisa digulir sampai
/// [last] terlihat utuh di atas nav bawah.
Future<void> _expectFits(WidgetTester tester, Finder last, String reason) async {
  expect(tester.takeException(), isNull, reason: reason);
  expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(_top), reason: reason);
  final navTop = tester.getRect(find.byType(BrutalBottomNav)).top;
  final main = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
  expect(tester.getRect(main).bottom, lessThanOrEqualTo(navTop + 0.5), reason: '$reason: viewport ketutup nav');
  final state = tester.state<ScrollableState>(main);
  state.position.jumpTo(state.position.maxScrollExtent);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: '$reason: setelah gulir');
  // Elemen terakhir + bayangannya di atas nav.
  expect(tester.getRect(last.last).bottom + AppShadow.lPlus, lessThanOrEqualTo(navTop), reason: '$reason: ketutup nav');
}

/// Gulir isi sheet ke bawah: tombol [label] terlihat di atas gesture bar.
Future<void> _expectSheetButton(WidgetTester tester, Size size, String label) async {
  expect(tester.takeException(), isNull);
  final sheet = find.byType(BrutalSheet);
  expect(tester.getRect(sheet).top, greaterThanOrEqualTo(_top));
  final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
  final state = tester.state<ScrollableState>(scroll);
  state.position.jumpTo(state.position.maxScrollExtent);
  await tester.pumpAndSettle();
  final button = tester.getRect(find.descendant(of: sheet, matching: find.widgetWithText(BrutalButton, label)));
  expect(button.bottom + AppShadow.lPlus, lessThanOrEqualTo(size.height - _gesture));
  expect(button.top, greaterThanOrEqualTo(_top));
  // Sheet di atas nav bawah (navigator root), bukan di belakangnya.
  final hit = tester.hitTestOnBinding(button.center);
  final nav = tester.renderObject(find.byType(BrutalBottomNav));
  expect(hit.path.any((e) => e.target == nav), isFalse, reason: 'tombol $label tertutup nav');
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name Budget kosong', (tester) async {
      await _pump(tester, size, AppRoutes.budget, null);
      await _expectFits(tester, buttonLabeled('Atur limit Belanja'), 'budget kosong');
    });

    testWidgets('$name Budget berisi: nama panjang, nominal besar, jebol', (tester) async {
      await _pump(tester, size, AppRoutes.budget, _seedBigBudget);
      expect(find.byType(BudgetRow), findsNWidgets(3));
      expect(dompiMood(tester), DompiMood.panic);
      await _expectFits(tester, buttonLabeled('Atur limit Belanja'), 'budget berisi');
    });

    testWidgets('$name Target kosong', (tester) async {
      await _pump(tester, size, '${AppRoutes.budget}?tab=target', null);
      await _expectFits(tester, find.byType(BrutalDashedButton), 'target kosong');
    });

    testWidgets('$name Target berisi: nama panjang, nominal besar, lewat tenggat', (tester) async {
      await _pump(tester, size, '${AppRoutes.budget}?tab=target', _seedBigGoals);
      expect(dompiMood(tester), DompiMood.celebrate);
      await _expectFits(tester, find.byType(BrutalDashedButton), 'target berisi');
    });

    testWidgets('$name sheet atur limit (pilih kategori) tidak ketutup', (tester) async {
      await _pump(tester, size, AppRoutes.budget, _seedBigBudget);
      await tester.tap(find.byTooltip('Atur limit baru'));
      await tester.pumpAndSettle();
      await _expectSheetButton(tester, size, 'Simpan');
    });

    testWidgets('$name sheet ubah limit + hapus tidak ketutup', (tester) async {
      await _pump(tester, size, AppRoutes.budget, _seedBigBudget);
      await tapVisible(tester, find.byKey(const ValueKey('budget-$makanId')));
      await _expectSheetButton(tester, size, 'Hapus limit');
    });

    testWidgets('$name sheet tabung (potong saldo) tidak ketutup', (tester) async {
      await _pump(tester, size, '${AppRoutes.budget}?tab=target', (c) async {
        await _seedBigGoals(c);
        for (final n in ['Jenius', 'OVO', 'ShopeePay', 'Bank Jago Syariah Utama']) {
          await c.read(walletRepositoryProvider).add(name: n, kind: WalletKind.ewallet, initialBalance: _huge);
        }
      });
      await tapVisible(tester, buttonLabeled('Tabung ke Liburan Bali'));
      await tester.tap(find.bySemanticsLabel('Potong saldo dompet').last);
      await tester.pumpAndSettle();
      await _expectSheetButton(tester, size, 'Tabung');
    });

    testWidgets('$name sheet ubah target + banyak setoran tidak ketutup', (tester) async {
      await _pump(tester, size, '${AppRoutes.budget}?tab=target', (c) async {
        await _seedBigGoals(c);
        final w = await c
            .read(walletRepositoryProvider)
            .add(name: 'Bank Jago Syariah Utama', kind: WalletKind.bank, initialBalance: _huge);
        final id = await addGoal(c, 'Liburan Bali bareng keluarga besar', _huge);
        for (var i = 0; i < 14; i++) {
          await c.read(goalRepositoryProvider).addDeposit(id, i.isEven ? 12345678901 : 500000,
              date: DateTime(2026, 12, 1 + i), fromWalletId: i.isEven ? w : null);
        }
      });
      await tapVisible(tester, buttonLabeled('Ubah target Liburan Bali bareng keluarga besar'));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('deposit-history')), findsOneWidget);
      // Tombol hapus setoran terakhir (paling lama) bisa digulir terlihat di atas gesture bar.
      final last = find.byTooltip('Hapus setoran Rp 12.345.678.901 tanggal 1 Des 2026');
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      expect(tester.getRect(last).bottom, lessThanOrEqualTo(size.height - _gesture));
      expect(tester.takeException(), isNull);
      await _expectSheetButton(tester, size, 'Hapus target');
    });

    testWidgets('$name sheet ubah target tidak ketutup', (tester) async {
      await _pump(tester, size, '${AppRoutes.budget}?tab=target', _seedBigGoals);
      await tapVisible(tester, buttonLabeled('Ubah target Liburan Bali'));
      await _expectSheetButton(tester, size, 'Hapus target');
    });
  }
}
