import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';

final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final walletBalancesProvider =
    StreamProvider((ref) => ref.watch(dbProvider).watchWalletBalances());

final recentTxProvider =
    StreamProvider((ref) => ref.watch(dbProvider).watchRecent(limit: 10));

final expenseCategoriesProvider = FutureProvider((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.categories)..where((c) => c.type.equalsValue(TxType.expense))).get();
});
