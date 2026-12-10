// Dompet paylater (T-38 UI): form (template, utang awal, limit, jatuh tempo),
// kartu (utang, sisa limit, jatuh tempo, Bayar tagihan), header total.
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/wallets/wallets_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'wallets_test_utils.dart';

Finder _inSheet(Finder f) => find.descendant(of: find.byType(BrutalSheet), matching: f);

/// Paylater utang 300.000 (limit 1.000.000, jatuh tempo tgl 10).
Future<int> _seedPaylater(ProviderContainer c) async {
  final id = await c.read(walletRepositoryProvider).add(
      name: 'SPayLater', kind: WalletKind.paylater, creditLimit: 1000000, dueDay: 10, initialBalance: -100000);
  await c.read(transactionRepositoryProvider)
      .add(type: TxType.expense, amount: 200000, walletId: id, categoryId: makanId, date: DateTime(2026, 12, 2));
  return id;
}

Future<List<Wallet>> _wallets(ProviderContainer c) {
  final db = c.read(dbProvider);
  return db.select(db.wallets).get();
}

void main() {
  testWidgets('tambah paylater lewat template: nama, warna, utang awal, limit, jatuh tempo', (tester) async {
    final c = await pumpWallets(tester);
    await tapVisible(tester, find.text('Tambah dompet'));
    expect(find.text('Pilih cepat'), findsNothing, reason: 'template hanya untuk jenis Paylater');
    await tester.tap(_inSheet(find.text('Paylater')));
    await tester.pumpAndSettle();
    await tester.tap(_inSheet(find.text('GoPayLater')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fieldOf('Nama dompet')).controller!.text, 'GoPayLater');
    // Nama tetap bisa diubah.
    await tester.enterText(fieldOf('Nama dompet'), 'GoPayLater Ilham');
    await tester.enterText(fieldOf('Utang awal (kalau ada)'), '250000');
    await tester.pump();
    expect(find.text('Jadi utang Rp 250.000'), findsOneWidget);
    await tester.enterText(fieldOf('Limit kredit (opsional)'), '2000000');
    await tapVisible(tester, find.byKey(const Key('due-day-field')));
    await tester.tap(find.byKey(const ValueKey('due-day-25')));
    await tester.pumpAndSettle();
    expect(find.text('Tiap tgl 25'), findsOneWidget);
    await tapVisible(tester, _inSheet(find.text('Simpan')));

    final w = (await _wallets(c)).singleWhere((w) => w.name == 'GoPayLater Ilham');
    expect(w.kind, WalletKind.paylater);
    expect(w.initialBalance, -250000);
    expect(w.creditLimit, 2000000);
    expect(w.dueDay, 25);
    expect(w.color, '#C9F2D0');
  });

  testWidgets('jatuh tempo bisa dikosongkan lagi', (tester) async {
    await pumpWallets(tester);
    await tapVisible(tester, find.text('Tambah dompet'));
    await tester.tap(_inSheet(find.text('Paylater')));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('due-day-field')));
    await tester.tap(find.byKey(const ValueKey('due-day-5')));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('due-day-field')));
    await tester.tap(find.text('Nggak ada jatuh tempo'));
    await tester.pumpAndSettle();
    expect(find.text('Belum diatur'), findsOneWidget);
  });

  testWidgets('kartu paylater: utang, sisa limit, jatuh tempo; total header tanpa paylater', (tester) async {
    await pumpWallets(tester, seed: (c) async {
      await seedWallets(c);
      await _seedPaylater(c);
    });
    expect(find.text('Rp 3.450.000'), findsOneWidget, reason: 'total non-paylater tetap');
    expect(find.byKey(const Key('wallets-paylater-debt')), findsOneWidget);
    expect(find.text('Utang paylater Rp 300.000'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('SPayLater'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Utang'), findsOneWidget);
    expect(find.text('Rp 300.000'), findsOneWidget);
    expect(find.text('Sisa limit Rp 700.000'), findsOneWidget);
    expect(find.text(dueDayLabel(10)), findsOneWidget);
  });

  testWidgets('sembunyikan saldo: utang paylater ikut disamarkan', (tester) async {
    await pumpWallets(tester, seed: (c) async {
      await _seedPaylater(c);
      await c.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, true);
    });
    expect(find.text('Utang paylater $hiddenRupiah'), findsOneWidget);
    expect(find.text('Sisa limit $hiddenRupiah'), findsOneWidget);
    expect(find.text('Rp 300.000'), findsNothing);
  });

  testWidgets('Bayar tagihan → Catat transfer ke dompet paylater', (tester) async {
    late int id;
    await pumpWalletsRouted(tester, seed: (c) async => id = await _seedPaylater(c));
    await tapVisible(tester, find.text('SPayLater'));
    expect(find.text('Top up'), findsNothing);
    await tapVisible(tester, find.text('Bayar tagihan'));
    expect(find.text('URL /add?type=transfer&to=$id'), findsOneWidget);
  });

  testWidgets('ubah paylater: utang awal tampil positif, limit & tanggal terisi', (tester) async {
    await pumpWallets(tester, seed: (c) => _seedPaylater(c));
    await tapVisible(tester, find.text('SPayLater'));
    await tapVisible(tester, find.bySemanticsLabel('Atur dompet SPayLater'));
    expect(tester.widget<TextField>(fieldOf('Utang awal (kalau ada)')).controller!.text, '100000');
    expect(tester.widget<TextField>(fieldOf('Limit kredit (opsional)')).controller!.text, '1000000');
    expect(find.text('Tiap tgl 10'), findsOneWidget);
    expect(find.text('Pilih cepat'), findsNothing);
  });
}
