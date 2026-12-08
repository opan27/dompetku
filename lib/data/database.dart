import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

// ─── Enum ────────────────────────────────────────────────────────────────
enum TxType { expense, income, transfer }

enum TxSource { manual, auto, ocr } // auto = dari notifikasi, ocr = scan struk

enum WalletKind { cash, bank, ewallet }

enum DebtDirection { theyOweMe, iOwe }

// ─── Tabel ───────────────────────────────────────────────────────────────
class Wallets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  IntColumn get kind => intEnum<WalletKind>()();
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  TextColumn get color => text().withDefault(const Constant('#C9F2D0'))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 30)();
  IntColumn get type => intEnum<TxType>()(); // expense atau income
  TextColumn get icon => text()(); // nama ikon, mis. 'food'
  TextColumn get color => text()();
}

class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get type => intEnum<TxType>()();
  IntColumn get amount => integer()(); // rupiah, selalu positif
  @ReferenceName('outgoingTransactions')
  IntColumn get walletId => integer().references(Wallets, #id)();
  @ReferenceName('incomingTransfers')
  IntColumn get toWalletId => integer().nullable().references(Wallets, #id)(); // khusus transfer
  IntColumn get categoryId => integer().nullable().references(Categories, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get date => dateTime()();
  IntColumn get source => intEnum<TxSource>().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  TextColumn get month => text()(); // format 'yyyy-MM'
  IntColumn get limitAmount => integer()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {categoryId, month}
      ];
}

class Goals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get target => integer()();
  IntColumn get saved => integer().withDefault(const Constant(0))();
  DateTimeColumn get deadline => dateTime().nullable()();
}

class Debts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get person => text()();
  IntColumn get direction => intEnum<DebtDirection>()();
  IntColumn get amount => integer()();
  IntColumn get paid => integer().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get dueDate => dateTime().nullable()();
}

// ─── Database ────────────────────────────────────────────────────────────
@DriftDatabase(tables: [Wallets, Categories, Transactions, Budgets, Goals, Debts])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'dompetku'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seed();
        },
      );

  Future<void> _seed() async {
    await batch((b) {
      b.insertAll(wallets, [
        WalletsCompanion.insert(name: 'Cash', kind: WalletKind.cash, color: const Value('#FFDCC7')),
        WalletsCompanion.insert(name: 'BCA', kind: WalletKind.bank, color: const Value('#CFE6FF')),
        WalletsCompanion.insert(name: 'GoPay', kind: WalletKind.ewallet, color: const Value('#C9F2D0')),
        WalletsCompanion.insert(name: 'Dana', kind: WalletKind.ewallet, color: const Value('#E4DBFF')),
      ]);
      b.insertAll(categories, [
        CategoriesCompanion.insert(name: 'Makan', type: TxType.expense, icon: 'food', color: '#FFDCC7'),
        CategoriesCompanion.insert(name: 'Transport', type: TxType.expense, icon: 'bike', color: '#CFE6FF'),
        CategoriesCompanion.insert(name: 'Kos', type: TxType.expense, icon: 'home', color: '#E4DBFF'),
        CategoriesCompanion.insert(name: 'Kuota', type: TxType.expense, icon: 'wifi', color: '#C9F2D0'),
        CategoriesCompanion.insert(name: 'Nongkrong', type: TxType.expense, icon: 'coffee', color: '#FFD1E1'),
        CategoriesCompanion.insert(name: 'Belanja', type: TxType.expense, icon: 'bag', color: '#FFF1A8'),
        CategoriesCompanion.insert(name: 'Gaji', type: TxType.income, icon: 'work', color: '#C9F2D0'),
        CategoriesCompanion.insert(name: 'Lainnya', type: TxType.income, icon: 'plus', color: '#FFF1A8'),
      ]);
    });
  }

  // ─── Query ─────────────────────────────────────────────────────────────

  /// Saldo tiap dompet = saldo awal + masuk − keluar − transfer keluar + transfer masuk.
  Stream<List<WalletBalance>> watchWalletBalances() {
    return customSelect(
      '''
      SELECT w.id, w.name, w.color,
        w.initial_balance
        + COALESCE((SELECT SUM(amount) FROM transactions t WHERE t.wallet_id = w.id AND t.type = 1), 0)
        - COALESCE((SELECT SUM(amount) FROM transactions t WHERE t.wallet_id = w.id AND t.type IN (0, 2)), 0)
        + COALESCE((SELECT SUM(amount) FROM transactions t WHERE t.to_wallet_id = w.id AND t.type = 2), 0)
        AS balance
      FROM wallets w WHERE w.archived = 0 ORDER BY w.id
      ''',
      readsFrom: {wallets, transactions},
    ).watch().map((rows) => rows
        .map((r) => WalletBalance(
              r.read<int>('id'),
              r.read<String>('name'),
              r.read<String>('color'),
              r.read<int>('balance'),
            ))
        .toList());
  }

  /// Transaksi terbaru beserta nama kategori dan dompet.
  Stream<List<TxView>> watchRecent({int limit = 20}) {
    final q = select(transactions).join([
      leftOuterJoin(categories, categories.id.equalsExp(transactions.categoryId)),
      innerJoin(wallets, wallets.id.equalsExp(transactions.walletId)),
    ])
      ..orderBy([OrderingTerm.desc(transactions.date)])
      ..limit(limit);
    return q.watch().map((rows) => rows
        .map((r) => TxView(
              r.readTable(transactions),
              r.readTableOrNull(categories),
              r.readTable(wallets),
            ))
        .toList());
  }

  /// Total pengeluaran per kategori di satu bulan ('yyyy-MM').
  Stream<List<CategoryTotal>> watchExpenseByCategory(DateTime month) {
    final start = DateTime(month.year, month.month);
    final end = DateTime(month.year, month.month + 1);
    final total = transactions.amount.sum();
    final q = select(transactions).join([
      innerJoin(categories, categories.id.equalsExp(transactions.categoryId)),
    ])
      ..where(transactions.type.equalsValue(TxType.expense) &
          transactions.date.isBiggerOrEqualValue(start) &
          transactions.date.isSmallerThanValue(end))
      ..addColumns([total])
      ..groupBy([categories.id])
      ..orderBy([OrderingTerm.desc(total)]);
    return q.watch().map((rows) => rows
        .map((r) => CategoryTotal(r.readTable(categories), r.read(total) ?? 0))
        .toList());
  }

  Future<int> addTransaction(TransactionsCompanion tx) => into(transactions).insert(tx);
}

// ─── Model bantu ─────────────────────────────────────────────────────────
class WalletBalance {
  WalletBalance(this.id, this.name, this.color, this.balance);
  final int id;
  final String name;
  final String color;
  final int balance;
}

class TxView {
  TxView(this.tx, this.category, this.wallet);
  final Transaction tx;
  final Category? category;
  final Wallet wallet;
}

class CategoryTotal {
  CategoryTotal(this.category, this.total);
  final Category category;
  final int total;
}
