import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('CategoryTile', () {
    Widget tile({bool selected = false, VoidCallback? onTap}) => CategoryTile(
          label: 'Makan',
          icon: const BrutalIcon(BrutalIcons.food, size: AppSize.categoryIcon),
          color: AppColors.peach,
          selected: selected,
          onTap: onTap,
        );

    testWidgets('ukuran 76×72, area sentuh ≥ 44, warna kategori & bayangan S', (tester) async {
      await tester.pumpWidget(wrap(tile(onTap: () {})));
      final p = tester.widget<BrutalPressable>(find.byType(BrutalPressable));
      expect(p.color, AppColors.peach);
      expect(p.shadow, AppShadow.s);
      expect(p.offset, Offset.zero);
      expect(tester.getSize(find.byType(AnimatedContainer)), const Size(AppSize.categoryTileWidth, AppSize.categoryTileHeight));
      expectMinTouch(tester, find.byType(CategoryTile));
      expect(find.text('Makan'), findsOneWidget);
    });

    testWidgets('terpilih: kuning, bayangan L+, naik −2, ditandai selected', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(tile(selected: true, onTap: () {})));
      final p = tester.widget<BrutalPressable>(find.byType(BrutalPressable));
      expect(p.color, AppColors.yellow);
      expect(p.shadow, AppShadow.lPlus);
      expect(p.offset, AppShadow.liftOffset);
      expect(
        tester.getSemantics(find.byType(CategoryTile)),
        containsSemantics(label: 'Kategori Makan', isButton: true, isSelected: true, hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('tap biasa & tap semantik memanggil onTap; nonaktif tanpa aksi', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(tile(onTap: () => taps++)));
      await tester.tap(find.byType(CategoryTile));
      tester.semantics.tap(find.semantics.byLabel('Kategori Makan'));
      expect(taps, 2);

      await tester.pumpWidget(wrap(tile()));
      expect(tester.getSemantics(find.byType(CategoryTile)), containsSemantics(hasTapAction: false, isEnabled: false));
      handle.dispose();
    });
  });

  group('TxRow', () {
    testWidgets('keluar: nominal pakai rupiah() bertanda −, hitam', (tester) async {
      await tester.pumpWidget(wrap(const TxRow(
        title: 'Makan siang',
        meta: 'GoPay · 12.10',
        amount: 25000,
        kind: TxRowKind.expense,
        color: AppColors.peach,
      )));
      final amount = rupiah(-25000, sign: true);
      expect(find.text(amount), findsOneWidget);
      expect(tester.widget<Text>(find.text(amount)).style!.color, AppColors.ink);
      expect(find.text('MS'), findsOneWidget);
      expect(find.text('GoPay · 12.10'), findsOneWidget);
      expect(find.text('AUTO'), findsNothing);
      expect(find.byType(DashedDivider), findsNothing);
    });

    testWidgets('masuk: hijau bertanda +, badge AUTO, inisial kustom, garis putus', (tester) async {
      await tester.pumpWidget(wrap(const TxRow(
        title: 'Gaji Desember',
        meta: 'BCA · 09.00',
        initials: 'GJ',
        amount: 5500000,
        kind: TxRowKind.income,
        color: AppColors.mint,
        auto: true,
        divider: true,
      )));
      final amount = rupiah(5500000, sign: true);
      expect(tester.widget<Text>(find.text(amount)).style!.color, AppColors.green);
      expect(find.text('GJ'), findsOneWidget);
      expect(find.text('AUTO'), findsOneWidget);
      expect(find.byType(DashedDivider), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('transfer tanpa tanda', (tester) async {
      await tester.pumpWidget(wrap(const TxRow(
        title: 'Pindah dana',
        amount: 100000,
        kind: TxRowKind.transfer,
        color: AppColors.sky,
      )));
      expect(find.text(rupiah(100000)), findsOneWidget);
    });

    testWidgets('label Semantics bermakna, ≥ 44, tap & tap semantik', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(TxRow(
        title: 'Makan',
        meta: '8 Des',
        amount: 25000,
        kind: TxRowKind.expense,
        color: AppColors.peach,
        auto: true,
        onTap: () => taps++,
      )));
      final label = 'Makan, keluar ${rupiah(25000)}, 8 Des, dicatat otomatis';
      expect(
        tester.getSemantics(find.byType(TxRow)),
        containsSemantics(label: label, isButton: true, hasTapAction: true),
      );
      expectMinTouch(tester, find.byType(TxRow));
      await tester.tap(find.byType(TxRow));
      tester.semantics.tap(find.semantics.byLabel(label));
      expect(taps, 2);
      handle.dispose();
    });

    testWidgets('tanpa onTap: bukan tombol, tanpa aksi tap', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const TxRow(
        title: 'Kuota',
        amount: 75000,
        kind: TxRowKind.expense,
        color: AppColors.mint,
      )));
      expect(
        tester.getSemantics(find.byType(TxRow)),
        containsSemantics(isButton: false, hasTapAction: false),
      );
      handle.dispose();
    });

    test('initialsOf', () {
      expect(TxRow.initialsOf('Makan siang'), 'MS');
      expect(TxRow.initialsOf('kuota'), 'KU');
      expect(TxRow.initialsOf('X'), 'X');
      expect(TxRow.initialsOf('  '), '');
    });

    testWidgets('judul panjang tidak overflow di layar sempit', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrap(const TxRow(
        title: 'Belanja bulanan di supermarket dekat kos yang jauh banget',
        meta: 'BCA · 11.20 · catatan panjang sekali',
        amount: 12345678901,
        kind: TxRowKind.expense,
        color: AppColors.butter,
        auto: true,
      )));
      expect(tester.takeException(), isNull);
    });
  });

  group('WalletCard', () {
    Widget card({
      bool selected = false,
      VoidCallback? onTap,
      VoidCallback? onTopUp,
      VoidCallback? onTransfer,
      VoidCallback? onHistory,
      int balance = 2800000,
    }) =>
        WalletCard(
          name: 'BCA',
          kindLabel: 'Bank',
          balance: balance,
          color: AppColors.sky,
          selected: selected,
          onTap: onTap,
          onTopUp: onTopUp,
          onTransfer: onTransfer,
          onHistory: onHistory,
        );

    testWidgets('menampilkan nama, badge jenis, saldo via rupiah(); aksi tersembunyi', (tester) async {
      await tester.pumpWidget(wrap(card(onTap: () {}, onTopUp: () {})));
      expect(find.text('BCA'), findsOneWidget);
      expect(find.text('Bank'), findsOneWidget);
      expect(find.text(rupiah(2800000)), findsOneWidget);
      expect(find.text('Top up'), findsNothing);
      final box = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer).first);
      final deco = box.decoration! as BoxDecoration;
      expect(deco.color, AppColors.sky);
      expect(deco.boxShadow!.single.offset, const Offset(AppShadow.m, AppShadow.m));
    });

    testWidgets('saldo minus tetap pakai rupiah()', (tester) async {
      await tester.pumpWidget(wrap(card(onTap: () {}, balance: -35000)));
      expect(find.text(rupiah(-35000)), findsOneWidget);
    });

    testWidgets('terpilih: bayangan XL, 3 tombol aksi ≥ 44 yang memanggil callback', (tester) async {
      final handle = tester.ensureSemantics();
      final log = <String>[];
      await tester.pumpWidget(wrap(card(
        selected: true,
        onTap: () => log.add('pilih'),
        onTopUp: () => log.add('topup'),
        onTransfer: () => log.add('transfer'),
        onHistory: () => log.add('riwayat'),
      )));
      await tester.pumpAndSettle();
      final deco = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer).first).decoration! as BoxDecoration;
      expect(deco.boxShadow!.single.offset, const Offset(AppShadow.xl, AppShadow.xl));
      for (final a in ['Top up', 'Transfer', 'Riwayat']) {
        final btn = find.ancestor(of: find.text(a), matching: find.byType(BrutalPressable));
        expectMinTouch(tester, btn);
        expect(tester.getSemantics(btn), containsSemantics(label: '$a BCA', isButton: true, hasTapAction: true));
      }
      await tester.tap(find.text('Top up'));
      await tester.tap(find.text('Riwayat'));
      tester.semantics.tap(find.semantics.byLabel('Transfer BCA'));
      expect(log, ['topup', 'riwayat', 'transfer']);
      handle.dispose();
    });

    testWidgets('kartu: label Semantics, selected, tap & tap semantik', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(card(onTap: () => taps++)));
      final label = 'Dompet BCA, Bank, saldo ${rupiah(2800000)}';
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        containsSemantics(label: label, isButton: true, isSelected: false, hasTapAction: true),
      );
      await tester.tap(find.text('BCA'));
      tester.semantics.tap(find.semantics.byLabel(label));
      expect(taps, 2);
      expectMinTouch(tester, find.byType(WalletCard));
      handle.dispose();
    });

    testWidgets('nonaktif tanpa aksi tap', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(card()));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Dompet BCA, Bank, saldo ${rupiah(2800000)}')),
        containsSemantics(hasTapAction: false, isEnabled: false),
      );
      handle.dispose();
    });

    testWidgets('terpilih: tidak ada tombol di dalam tombol; aksi jadi saudara area info', (tester) async {
      final handle = tester.ensureSemantics();
      final log = <String>[];
      await tester.pumpWidget(wrap(card(
        selected: true,
        onTap: () => log.add('pilih'),
        onTopUp: () => log.add('topup'),
        onTransfer: () => log.add('transfer'),
        onHistory: () => log.add('riwayat'),
      )));
      await tester.pumpAndSettle();
      expectNoNestedButtons(tester);

      final label = 'Dompet BCA, Bank, saldo ${rupiah(2800000)}';
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        containsSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      // Tap semantik tiap node memanggil callback-nya sendiri saja.
      tester.semantics.tap(find.semantics.byLabel(label));
      for (final a in ['Top up', 'Transfer', 'Riwayat']) {
        tester.semantics.tap(find.semantics.byLabel('$a BCA'));
      }
      expect(log, ['pilih', 'topup', 'transfer', 'riwayat']);

      // Tap jari di tombol aksi tidak ikut memilih kartu.
      log.clear();
      for (final a in ['Top up', 'Transfer', 'Riwayat']) {
        await tester.tap(find.text(a));
        await tester.pumpAndSettle();
      }
      expect(log, ['topup', 'transfer', 'riwayat']);
      handle.dispose();
    });

    testWidgets('tampilan sama: padding kartu 16 & jarak info↔aksi 10', (tester) async {
      await tester.pumpWidget(wrap(SizedBox(
        width: 340,
        child: card(selected: true, onTap: () {}, onTopUp: () {}, onTransfer: () {}, onHistory: () {}),
      )));
      await tester.pumpAndSettle();
      final cardRect = tester.getRect(find.byType(WalletCard));
      // Garis 3 + padding 16 = isi mulai 19 px dari tepi kartu (kartu naik −2,−2 saat terpilih).
      final nameTop = tester.getTopLeft(find.text('BCA'));
      expect(nameTop.dx - cardRect.left, AppStroke.thick + AppSpace.card + AppShadow.liftOffset.dx);
      final topUp = find.ancestor(of: find.text('Top up'), matching: find.byType(BrutalPressable));
      final saldo = find.ancestor(of: find.text(rupiah(2800000)), matching: find.byType(FittedBox));
      // Tombol aksi 40 px dipusatkan di area sentuh 44 px.
      final actionTop = tester.getTopLeft(topUp).dy;
      expect(actionTop - tester.getBottomLeft(saldo).dy, AppSpace.lg);
      expect(cardRect.bottom - tester.getBottomLeft(topUp).dy, AppStroke.thick + AppSpace.card - AppShadow.liftOffset.dy);
    });
  });
}
