// Data contoh untuk test Statistik (mirip angka di docs/design/04-statistik.html).
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ID seed default: dompet BCA 2; kategori Makan 1, Transport 2, Kos 3,
// Kuota 4, Nongkrong 5, Belanja 6.
const bca = 2, makan = 1, transport = 2, kos = 3, kuota = 4, nongkrong = 5, belanja = 6;

Future<void> addExpense(ProviderContainer c, int amount, DateTime date, {int? categoryId = makan}) =>
    c.read(transactionRepositoryProvider).add(
          type: TxType.expense,
          amount: amount,
          walletId: bca,
          categoryId: categoryId,
          date: date,
        );

/// Jul–Des 2026: 2,6jt · 2,9jt · 2,4jt · 2,8jt · 2,71jt · 3,12jt. Desember
/// terbagi ke 6 kategori (Makan terbesar, Belanja terkecil); Sabtu paling boros.
Future<void> seedSixMonths(ProviderContainer c) async {
  await addExpense(c, 2600000, DateTime(2026, 7, 10));
  await addExpense(c, 2900000, DateTime(2026, 8, 10));
  await addExpense(c, 2400000, DateTime(2026, 9, 10));
  await addExpense(c, 2800000, DateTime(2026, 10, 10));
  await addExpense(c, 2710000, DateTime(2026, 11, 10));
  // Desember: total 3.120.000. Sabtu 5 Des paling besar.
  await addExpense(c, 1150000, DateTime(2026, 12, 5, 12));
  await addExpense(c, 900000, DateTime(2026, 12, 1), categoryId: kos);
  await addExpense(c, 420000, DateTime(2026, 12, 2), categoryId: transport);
  await addExpense(c, 300000, DateTime(2026, 12, 3), categoryId: kuota);
  await addExpense(c, 200000, DateTime(2026, 12, 4), categoryId: nongkrong);
  await addExpense(c, 150000, DateTime(2026, 12, 7), categoryId: belanja);
}
