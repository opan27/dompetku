// Test komponen inti yang ditambah/diubah untuk layar Dompet (T-16):
// WalletCard.balanceHidden, BrutalDashedButton, BrutalColorPicker, BrutalSheet.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

void main() {
  testWidgets('WalletCard balanceHidden menyamarkan saldo (layar & pembaca layar)', (tester) async {
    await tester.pumpWidget(wrap(WalletCard(
      name: 'BCA',
      kindLabel: 'Bank',
      balance: 2800000,
      color: AppColors.sky,
      onTap: () {},
      balanceHidden: true,
    )));
    expect(find.text(hiddenRupiah), findsOneWidget);
    expect(find.text('Rp 2.800.000'), findsNothing);
    expect(find.bySemanticsLabel('Dompet BCA, Bank, saldo disembunyikan'), findsOneWidget);
  });

  testWidgets('BrutalDashedButton: label, tap, tinggi 56', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(BrutalDashedButton(label: 'Tambah dompet', onPressed: () => taps++)));
    expect(tester.getSize(find.byType(BrutalDashedButton)).height, AppSize.dashedButton);
    await tester.tap(find.text('Tambah dompet'));
    expect(taps, 1);
    expect(find.bySemanticsLabel('Tambah dompet'), findsOneWidget);
  });

  testWidgets('BrutalColorPicker: pilih warna, terpilih ditandai, sentuh ≥ 44', (tester) async {
    Color? picked;
    await tester.pumpWidget(wrap(StatefulBuilder(
      builder: (context, setState) => BrutalColorPicker(
        selected: picked ?? AppColors.mint,
        onChanged: (c) => setState(() => picked = c),
      ),
    )));
    expect(find.byType(BrutalPressable), findsNWidgets(AppPalette.pastel.length));
    for (final c in AppPalette.pastel) {
      expectMinTouch(tester, find.bySemanticsLabel('Warna ${paletteColorName(c)}'));
    }
    await tester.tap(find.bySemanticsLabel('Warna Ungu lilac'));
    await tester.pump();
    expect(picked, AppColors.lilac);
    final lilac = tester.widget<BrutalPressable>(
        find.byWidgetPredicate((w) => w is BrutalPressable && w.color == AppColors.lilac));
    expect(lilac.selected, isTrue);
    expect(lilac.offset, AppShadow.liftOffset);
  });

  testWidgets('showBrutalSheet menampilkan BrutalSheet dengan judul & bisa ditutup', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: BrutalButton(
              label: 'Buka',
              onPressed: () => showBrutalSheet<void>(
                context,
                (ctx) => BrutalSheet(title: 'Judul sheet', children: [
                  BrutalButton(label: 'Tutup', onPressed: () => Navigator.of(ctx).pop()),
                ]),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('Judul sheet'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
  });
}
