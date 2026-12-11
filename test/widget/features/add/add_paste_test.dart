// Tombol "Tempel dari notifikasi" di Catat: baca clipboard, isi jenis,
// nominal & catatan; tidak terbaca → snackbar. Ada di kedua flavor, tidak
// ada di mode edit, dan tidak mendorong Simpan keluar layar.
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/features/add/add_controller.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/add/widgets/amount_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'add_harness.dart';

/// Teks notifikasi yang dikenali parser (pemasukan dari GOOGLE IRELAND LTD).
const incomeText = 'Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD';

final _paste = find.byTooltip(AmountCard.pasteLabel);

Future<void> _pumpAdd(WidgetTester tester, String? clip,
    {AppFlavor flavor = AppFlavor.lite, Size size = const Size(390, 844)}) async {
  await pumpApp(tester, const AddScreen(), size: size, overrides: [
    appFlavorProvider.overrideWithValue(flavor),
    clipboardTextProvider.overrideWithValue(() async => clip),
  ]);
}

void main() {
  for (final flavor in AppFlavor.values) {
    testWidgets('${flavor.name}: tempel teks notifikasi → jenis, nominal, catatan terisi', (tester) async {
      await _pumpAdd(tester, incomeText, flavor: flavor);
      expect(_paste, findsOneWidget);
      expectMinTouch(tester, _paste);
      await tester.tap(_paste);
      await tester.pumpAndSettle();
      expect(find.text('Rp 150.000'), findsOneWidget);
      final tabs = tester.widget<BrutalTabs<TxType>>(find.byType(BrutalTabs<TxType>));
      expect(tabs.value, TxType.income);
      expect(find.bySemanticsLabel('Catatan: GOOGLE IRELAND LTD'), findsOneWidget);
      // Dompet tetap pilihan user (dompet pertama, tidak diganti).
      expect(saveEnabled(tester), isTrue);
    });
  }

  testWidgets('tersimpan dengan sumber auto & dompet pilihan', (tester) async {
    final c = await pumpApp(tester, const AddScreen(), overrides: [
      clipboardTextProvider.overrideWithValue(() async => incomeText),
    ]);
    await tester.tap(_paste);
    await tester.pumpAndSettle();
    await tester.tap(walletChip('add-wallets', 'GoPay'));
    await tester.pumpAndSettle();
    await tapSave(tester);
    final tx = (await allTx(c)).single;
    expect(tx.amount, 150000);
    expect(tx.type, TxType.income);
    expect(tx.walletId, gopay);
    expect(tx.note, 'GOOGLE IRELAND LTD');
    expect(tx.source, TxSource.auto);
  });

  for (final clip in [null, '', 'Halo, besok jadi ngopi?']) {
    testWidgets('clipboard "${clip ?? 'null'}" → snackbar, form tidak berubah', (tester) async {
      await _pumpAdd(tester, clip);
      await tester.tap(_paste);
      await tester.pumpAndSettle();
      expect(find.text(pasteNotFoundMessage), findsOneWidget);
      expect(find.text('Rp 0'), findsOneWidget);
    });
  }

  testWidgets('mode edit: tombol tempel tidak ada', (tester) async {
    final (db, id) =
        await seededDb((r) => r.add(type: TxType.expense, amount: 5000, walletId: cash, categoryId: makan));
    await pumpApp(tester, AddScreen(txId: id), db: db);
    expect(_paste, findsNothing);
  });

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';
    testWidgets('$name + teks 1.15 + status/gesture bar: tombol tempel & Simpan terlihat', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpAdd(tester, incomeText, size: size);
      expect(tester.takeException(), isNull);
      final paste = tester.getRect(_paste);
      final card = tester.getRect(find.byType(AmountCard));
      expect(paste.top, greaterThanOrEqualTo(card.top));
      expect(paste.right, lessThanOrEqualTo(card.right));
      expectMinTouch(tester, _paste);
      await tester.tap(_paste);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final save = tester.getRect(find.widgetWithText(BrutalButton, 'Simpan'));
      expect(save.bottom + AppShadow.l, lessThanOrEqualTo(size.height - 48));
    });
  }
}
