// Helper bersama test layar Catat (T-13).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

// ID seed default: dompet Cash 1, BCA 2, GoPay 3, Dana 4; kategori
// pengeluaran Makan 1, Transport 2; pemasukan Gaji 7, Lainnya 8.
const cash = 1, bca = 2, gopay = 3, makan = 1, transport = 2, gaji = 7;

TransactionRepository txRepo(ProviderContainer c) => c.read(transactionRepositoryProvider);

Future<List<Transaction>> allTx(ProviderContainer c) async =>
    (await txRepo(c).getTransactions(const TxFilter(limit: 100))).map((v) => v.tx).toList();

/// Saldo per id dompet (dompet aktif).
Future<Map<int, int>> balances(ProviderContainer c) async {
  final list = await c.read(walletRepositoryProvider).watchWallets().first;
  return {for (final w in list) w.id: w.balance};
}

/// Ketik nominal lewat keypad, mis. `typeAmount(tester, ['2', '5', '000'])`.
Future<void> typeAmount(WidgetTester tester, List<String> keys) async {
  for (final k in keys) {
    final key = find.descendant(of: find.byType(Keypad), matching: find.text(k));
    await tester.ensureVisible(key); // layar kecil: keypad di bawah lipatan
    await tester.pump(); // posisi baru baru dipakai setelah layout
    await tester.tap(key);
    await tester.pump();
  }
}

/// Tombol Simpan aktif?
bool saveEnabled(WidgetTester tester) =>
    tester.widget<BrutalButton>(find.widgetWithText(BrutalButton, 'Simpan')).onPressed != null;

Future<void> tapSave(WidgetTester tester) async {
  await tester.tap(find.text('Simpan'));
  await tester.pumpAndSettle();
}

/// Chip dompet [name] di baris ber-[rowKey] ('add-wallets', 'add-from-wallets', 'add-to-wallets').
Finder walletChip(String rowKey, String name) =>
    find.descendant(of: find.byKey(Key(rowKey)), matching: find.text(name));

/// Halaman awal dengan tombol yang membuka AddScreen (supaya pop terlihat).
class AddHost extends StatelessWidget {
  const AddHost({super.key, this.txId});
  final int? txId;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AddScreen(txId: txId))),
            child: const Text('Buka catat'),
          ),
        ),
      );
}

/// DB uji + satu transaksi hasil [seed] (lewat repository). Mengembalikan (db, id).
Future<(AppDatabase, int)> seededDb(Future<int> Function(TransactionRepository repo) seed) async {
  final db = createTestDb();
  final id = await seed(TransactionRepository(db));
  return (db, id);
}

/// Pompa [AddHost] lalu buka AddScreen([txId]).
Future<ProviderContainer> pumpViaHost(WidgetTester tester,
    {AppDatabase? db, int? txId, List<Override> overrides = const [], Size size = const Size(390, 844)}) async {
  final c = await pumpApp(tester, AddHost(txId: txId), db: db, overrides: overrides, size: size);
  await tester.tap(find.text('Buka catat'));
  await tester.pumpAndSettle();
  return c;
}
