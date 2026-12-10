import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/history/history_screen.dart';
import 'package:dompetku/features/home/home_screen.dart';
import 'package:dompetku/features/wallets/wallets_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

// ID seed default: dompet Cash 1, BCA 2, GoPay 3, Dana 4; kategori Makan 1,
// Transport 2, Kos 3, Gaji 7.
const _bca = 2, _gopay = 3, _makan = 1, _transport = 2, _gaji = 7;

TransactionRepository _tx(ProviderContainer c) => c.read(transactionRepositoryProvider);

/// Gaji 4.250.000 + 2 pengeluaran (saldo 4.207.000).
Future<void> _seedBasic(ProviderContainer c) async {
  await _tx(c).add(type: TxType.income, amount: 4250000, walletId: _bca, categoryId: _gaji, note: 'Gaji Desember', date: DateTime(2026, 12, 1, 9));
  await _tx(c).add(type: TxType.expense, amount: 25000, walletId: _gopay, categoryId: _makan, note: 'Makan siang', date: DateTime(2026, 12, 8, 9), source: TxSource.auto);
  await _tx(c).add(type: TxType.expense, amount: 18000, walletId: _gopay, categoryId: _transport, note: 'Ojek online', date: DateTime(2026, 12, 7, 18));
}

/// Budget Makan 100.000 bulan ini dengan pengeluaran [spent].
Future<void> _seedBudget(ProviderContainer c, int spent) async {
  await c.read(budgetRepositoryProvider).setLimit(categoryId: _makan, month: '2026-12', limitAmount: 100000);
  await _tx(c).add(type: TxType.expense, amount: spent, walletId: _gopay, categoryId: _makan, date: DateTime(2026, 12, 8, 8));
}

/// Pompa Beranda lalu isi data, tunggu stream DB.
Future<ProviderContainer> _pumpHome(WidgetTester tester, Future<void> Function(ProviderContainer c) seed,
    {Size size = const Size(390, 844)}) async {
  final c = await pumpApp(tester, const HomeScreen(), size: size);
  await seed(c);
  await tester.pumpAndSettle();
  return c;
}

Future<void> _scrollTo(WidgetTester tester, Finder f) =>
    tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);

/// Teks yang memuat nominal rupiah asli (bukan samaran).
Iterable<String> _visibleAmounts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .where((s) => RegExp(r'Rp \d').hasMatch(s));

void main() {
  testWidgets('render dengan data: sapaan, saldo, ringkasan bulan, transaksi terakhir', (tester) async {
    await _pumpHome(tester, (c) async {
      await c.read(settingsRepositoryProvider).setString(SettingKeys.nickname, 'Ilham Pratama');
      await _seedBasic(c);
    });
    expect(tester.takeException(), isNull);
    expect(find.text('dompetku'), findsOneWidget);
    expect(find.text('Hai, Ilham Pratama!'), findsOneWidget);
    expect(find.text('IP'), findsOneWidget);
    expect(find.text('Rp 4.207.000'), findsOneWidget);
    expect(find.text('▲ Rp 4.250.000 masuk'), findsOneWidget);
    expect(find.text('▼ Rp 43.000 keluar'), findsOneWidget);
    for (final l in ['Catat', 'Scan struk', 'Transfer', 'Target']) {
      expect(find.text(l), findsOneWidget);
    }
    await _scrollTo(tester, find.text('Ojek online'));
    expect(find.byType(TxRow), findsNWidgets(3));
    expect(find.text('Makan siang'), findsOneWidget);
    expect(find.text('GoPay · 09.00'), findsOneWidget);
    expect(find.text('GoPay · kemarin'), findsOneWidget);
    expect(find.text('BCA · 1 Des'), findsOneWidget);
    expect(find.text('AUTO'), findsOneWidget);
    expect(find.text('+Rp 4.250.000'), findsOneWidget);
    expect(find.text('−Rp 25.000'), findsOneWidget);
  });

  testWidgets('tanpa nama panggilan: sapaan umum', (tester) async {
    await _pumpHome(tester, (_) async {});
    expect(find.text('Hai, kamu!'), findsOneWidget);
  });

  testWidgets('maks 5 transaksi terakhir & saldo realtime setelah transaksi disimpan', (tester) async {
    final c = await _pumpHome(tester, _seedBasic);
    expect(find.text('Rp 4.207.000'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await _tx(c).add(type: TxType.expense, amount: 1000, walletId: _gopay, categoryId: _makan, note: 'Jajan $i', date: DateTime(2026, 12, 8, 9, 30 + i));
    }
    await tester.pumpAndSettle();
    expect(find.text('Rp 4.203.000'), findsOneWidget);
    await _scrollTo(tester, find.text('Lihat semua'));
    expect(find.byType(TxRow), findsNWidgets(5));
  });

  testWidgets('count-up: naik bertahap lalu berhenti tepat di nilai saldo', (tester) async {
    final c = await pumpApp(tester, const HomeScreen(), motion: true, settle: false);
    await _tx(c).add(type: TxType.income, amount: 4250000, walletId: _bca, categoryId: _gaji, date: testNow);
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
    expect(find.byType(CountUpRupiah), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Rp 4.250.000'), findsNothing, reason: 'masih berjalan');
    await tester.pump(AppDuration.countUp);
    expect(find.text('Rp 4.250.000'), findsOneWidget);
  });

  testWidgets('kurangi gerak: saldo langsung tampil final', (tester) async {
    final db = createTestDb();
    await TransactionRepository(db).add(type: TxType.income, amount: 777000, walletId: _bca, categoryId: _gaji, date: testNow);
    await pumpApp(tester, const HomeScreen(), db: db, settle: false);
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
    expect(find.text('Rp 777.000'), findsOneWidget);
  });

  testWidgets('sembunyikan saldo: tersimpan di settings & semua nominal tersamar', (tester) async {
    final handle = tester.ensureSemantics();
    final c = await _pumpHome(tester, (c) async {
      await _seedBasic(c);
      await _seedBudget(c, 85000);
    });
    expect(_visibleAmounts(tester), isNotEmpty);

    await tester.tap(find.byTooltip('Sembunyikan saldo'));
    await tester.pumpAndSettle();
    expect(await c.read(settingsRepositoryProvider).getBool(SettingKeys.hideBalance), isTrue);
    expect(find.byTooltip('Tampilkan saldo'), findsOneWidget);
    expect(find.text(hiddenRupiah), findsWidgets);
    expect(find.text('▲ $hiddenRupiah masuk'), findsOneWidget);
    expect(find.bySemanticsLabel('Total saldo disembunyikan'), findsOneWidget);
    await _scrollTo(tester, find.byType(TxRow).last);
    expect(_visibleAmounts(tester), isEmpty, reason: 'semua nominal di Beranda disamarkan');
    // Pembaca layar juga tidak mendengar nominal.
    expect(find.bySemanticsLabel(RegExp(r'Rp \d')), findsNothing);

    await tester.tap(find.byTooltip('Tampilkan saldo'));
    await tester.pumpAndSettle();
    expect(await c.read(settingsRepositoryProvider).getBool(SettingKeys.hideBalance), isFalse);
    expect(_visibleAmounts(tester), isNotEmpty);
    handle.dispose();
  });

  testWidgets('setting sembunyikan saldo dipakai saat Beranda dibuka', (tester) async {
    final db = createTestDb();
    await SettingsRepository(db).setBool(SettingKeys.hideBalance, true);
    await pumpApp(tester, const HomeScreen(), db: db);
    expect(find.text(hiddenRupiah), findsOneWidget);
    expect(find.byTooltip('Tampilkan saldo'), findsOneWidget);
  });

  group('kartu peringatan budget', () {
    testWidgets('tidak tampil kalau aman', (tester) async {
      await _pumpHome(tester, (c) => _seedBudget(c, 10000));
      expect(find.byType(BrutalProgress), findsNothing);
      expect(find.textContaining('Budget makan'), findsNothing);
    });

    testWidgets('hati-hati: chip %, progress, Dompi panik, sisa per hari', (tester) async {
      await _pumpHome(tester, (c) => _seedBudget(c, 85000));
      expect(find.text('Budget makan'), findsOneWidget);
      expect(find.text('85% · hati-hati'), findsOneWidget);
      expect(tester.widget<BrutalProgress>(find.byType(BrutalProgress)).tone, BrutalProgressTone.warning);
      // Mode gaji tanpa Gaji tercatat → periode 1 Des – ±30 Des (sehari
      // sebelum hari kerja terakhir Des, Kamis 31). 15.000 ÷ 23 hari (8–30 Des) = 652.
      expect(find.text('Sisa Rp 15.000 buat 23 hari, maks Rp 652 per hari. Rem dikit dulu ya!'), findsOneWidget);
      final moods = tester.widgetList<DompiMascot>(find.byType(DompiMascot)).map((d) => d.mood);
      expect(moods, contains(DompiMood.panic));
    });

    testWidgets('jebol: chip jebol merah & Dompi kartu saldo panik', (tester) async {
      await _pumpHome(tester, (c) => _seedBudget(c, 120000));
      expect(find.text('120% · jebol'), findsOneWidget);
      expect(find.textContaining('Udah lewat Rp 20.000'), findsOneWidget);
      expect(tester.widget<BrutalProgress>(find.byType(BrutalProgress)).tone, BrutalProgressTone.danger);
      final moods = tester.widgetList<DompiMascot>(find.byType(DompiMascot)).map((d) => d.mood).toList();
      expect(moods.where((m) => m == DompiMood.panic), hasLength(2));
    });
  });

  testWidgets('state kosong ramah dengan Dompi & tanpa "Lihat semua"', (tester) async {
    await _pumpHome(tester, (_) async {});
    await _scrollTo(tester, find.text('Catat sekarang'));
    expect(find.text('Belum ada transaksi nih'), findsOneWidget);
    expect(find.text('Lihat semua'), findsNothing);
    expect(find.byType(TxRow), findsNothing);
    expect(find.text('Rp 0'), findsOneWidget);
    final moods = tester.widgetList<DompiMascot>(find.byType(DompiMascot)).map((d) => d.mood);
    expect(moods, everyElement(DompiMood.happy));
  });

  group('navigasi', () {
    Future<ProviderContainer> pumpRouter(WidgetTester tester) async {
      // Layar Catat lama overflow di 844 (ditulis ulang di T-13) → layar lebih tinggi.
      final c = await pumpRouterApp(tester, size: const Size(390, 900));
      await _seedBasic(c);
      await tester.pumpAndSettle();
      return c;
    }

    String location(ProviderContainer c) =>
        c.read(routerProvider).routerDelegate.currentConfiguration.last.matchedLocation;

    testWidgets('tap transaksi membuka edit', (tester) async {
      final c = await pumpRouter(tester);
      final list = await _tx(c).getTransactions(const TxFilter());
      final makan = list.firstWhere((v) => v.tx.note == 'Makan siang').tx.id;
      await _scrollTo(tester, find.text('Makan siang'));
      await tester.tap(find.text('Makan siang'));
      await tester.pumpAndSettle();
      expect(find.byType(AddScreen), findsOneWidget);
      expect(tester.widget<AddScreen>(find.byType(AddScreen)).txId, makan);
      expect(location(c), AppRoutes.add);
    });

    testWidgets('"Lihat semua" membuka Riwayat', (tester) async {
      final c = await pumpRouter(tester);
      await _scrollTo(tester, find.text('Lihat semua'));
      await tester.tap(find.text('Lihat semua'));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(location(c), AppRoutes.history);
    });

    testWidgets('tombol cepat Transfer membuka Catat bertipe transfer', (tester) async {
      final c = await pumpRouter(tester);
      await tester.tap(find.bySemanticsLabel('Transfer').first);
      await tester.pumpAndSettle();
      expect(find.byType(AddScreen), findsOneWidget);
      final add = tester.widget<AddScreen>(find.byType(AddScreen));
      expect(add.txId, isNull);
      expect(add.initialType, TxType.transfer);
      expect(location(c), AppRoutes.add);
      expect(find.byType(WalletsScreen), findsNothing);
    });

    testWidgets('tombol cepat Catat membuka /add', (tester) async {
      final c = await pumpRouter(tester);
      await tester.tap(find.bySemanticsLabel('Catat').first);
      await tester.pumpAndSettle();
      expect(find.byType(AddScreen), findsOneWidget);
      expect(tester.widget<AddScreen>(find.byType(AddScreen)).txId, isNull);
      expect(location(c), AppRoutes.add);
    });
  });

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('tanpa overflow di ${size.width.toInt()}×${size.height.toInt()} (data panjang)', (tester) async {
      await _pumpHome(tester, size: size, (c) async {
        await c.read(settingsRepositoryProvider).setString(SettingKeys.nickname, 'Nama Panggilan Yang Sangat Panjang Sekali');
        await _tx(c).add(type: TxType.income, amount: 987654321000, walletId: _bca, categoryId: _gaji, date: testNow);
        for (var i = 0; i < 4; i++) {
          await _tx(c).add(type: TxType.expense, amount: 123456789, walletId: _gopay, categoryId: _makan, note: 'Catatan transaksi yang panjang banget sampai tidak muat $i', date: testNow);
        }
        await _seedBudget(c, 120000);
      });
      expect(tester.takeException(), isNull);
      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < 20; i++) {
        final pos = tester.state<ScrollableState>(scrollable).position;
        if (pos.pixels >= pos.maxScrollExtent) break;
        await tester.drag(scrollable, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.byType(TxRow), findsWidgets);
    });
  }

  testWidgets('aksesibilitas: target ≥ 44, label tombol ikon, tanpa tombol bersarang', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpHome(tester, size: const Size(320, 640), (c) async {
      await _seedBasic(c);
      await _seedBudget(c, 85000);
    });
    expectNoNestedButtons(tester);
    expect(find.byTooltip('Notifikasi'), findsOneWidget);
    expectMinTouch(tester, find.byTooltip('Sembunyikan saldo'));
    expectMinTouch(tester, find.byTooltip('Notifikasi'));
    // Tombol cepat (dan semua tombol "kepencet" lain) ≥ 44 walau layar sempit.
    final pressables = find.byType(BrutalPressable);
    expect(pressables, findsAtLeastNWidgets(5));
    for (final e in pressables.evaluate()) {
      final size = tester.getSize(find.byWidget(e.widget));
      expect(size.width, greaterThanOrEqualTo(AppSize.minTouch));
      expect(size.height, greaterThanOrEqualTo(AppSize.minTouch));
    }
    await _scrollTo(tester, find.text('Lihat semua'));
    expectMinTouch(tester, find.byType(BrutalLink));
    expectNoNestedButtons(tester);
    handle.dispose();
  });
}
