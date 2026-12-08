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

  /// Urutan tampil (v3); kecil dulu, seri diurutkan dengan id.
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@TableIndex(name: 'idx_transactions_date', columns: {#date})
@TableIndex(name: 'idx_transactions_wallet_id', columns: {#walletId})
@TableIndex(name: 'idx_transactions_category_id', columns: {#categoryId})
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get type => intEnum<TxType>()();
  // Rupiah, selalu positif (CHECK di DB sejak v3).
  IntColumn get amount => integer()
      // ignore: recursive_getters
      .check(amount.isBiggerThanValue(0))();
  @ReferenceName('outgoingTransactions')
  IntColumn get walletId => integer().references(Wallets, #id)();
  @ReferenceName('incomingTransfers')
  IntColumn get toWalletId =>
      integer().nullable().references(Wallets, #id)(); // khusus transfer
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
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

/// Riwayat setoran ke target tabungan (v2).
@TableIndex(name: 'idx_goal_deposits_goal_id', columns: {#goalId})
class GoalDeposits extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get goalId =>
      integer().references(Goals, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer()(); // rupiah, selalu positif
  DateTimeColumn get date => dateTime()();
}

/// Riwayat cicilan/pembayaran utang-piutang (v2).
@TableIndex(name: 'idx_debt_payments_debt_id', columns: {#debtId})
class DebtPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get debtId =>
      integer().references(Debts, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer()(); // rupiah, selalu positif
  DateTimeColumn get date => dateTime()();
}

/// Tagihan rutin bulanan, mis. kos, langganan (v2).
class RecurringBills extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  IntColumn get amount => integer()(); // rupiah
  IntColumn get categoryId => integer()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.setNull)();
  IntColumn get walletId => integer().references(Wallets, #id)();
  // Tanggal jatuh tempo 1–31; pola CHECK Drift memang merujuk getter sendiri.
  IntColumn get dayOfMonth => integer()
      // ignore: recursive_getters
      .check(dayOfMonth.isBetweenValues(1, 31))();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
}

/// Preferensi key-value (v2): bioEnabled, autoCaptureEnabled,
/// billReminderEnabled, theme, streak, dll. Nilai disimpan sebagai teks.
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

// ─── Database ────────────────────────────────────────────────────────────
@DriftDatabase(tables: [
  Wallets,
  Categories,
  Transactions,
  Budgets,
  Goals,
  Debts,
  GoalDeposits,
  DebtPayments,
  RecurringBills,
  Settings,
])
class AppDatabase extends _$AppDatabase {
  /// [executor] opsional, untuk test (mis. `NativeDatabase.memory()`).
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'dompetku'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seed();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // v1 → v2: tabel riwayat, tagihan rutin, settings + index transaksi.
            await m.createTable(goalDeposits);
            await m.createTable(debtPayments);
            await m.createTable(recurringBills);
            await m.createTable(settings);
            await m.createIndex(idxTransactionsDate);
            await m.createIndex(idxTransactionsWalletId);
            await m.createIndex(idxTransactionsCategoryId);
            await m.createIndex(idxGoalDepositsGoalId);
            await m.createIndex(idxDebtPaymentsDebtId);
          }
          if (from < 3) await _migrateToV3(m);
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// v2 → v3: `categories.sort_order` (awal = id) dan CHECK(amount > 0) di
  /// transactions. CHECK butuh rebuild tabel, jadi FK dimatikan selama
  /// rebuild lalu dicek ulang dengan `PRAGMA foreign_key_check`.
  Future<void> _migrateToV3(Migrator m) async {
    await m.addColumn(categories, categories.sortOrder);
    await customStatement('UPDATE categories SET sort_order = id');

    await customStatement('PRAGMA foreign_keys = OFF');
    try {
      await transaction(() async {
        // Baris lama dengan nominal ≤ 0 melanggar CHECK baru dan tidak
        // mungkin dibuat lewat repository; dibuang supaya rebuild tidak gagal.
        await customStatement('DELETE FROM transactions WHERE amount <= 0');
        // alterTable menyalin data & membuat ulang index transaksi.
        await m.alterTable(TableMigration(transactions));
      });
      final broken = await customSelect('PRAGMA foreign_key_check').get();
      if (broken.isNotEmpty) {
        throw StateError(
            'Migrasi v3: ${broken.length} pelanggaran foreign key.');
      }
    } finally {
      await customStatement('PRAGMA foreign_keys = ON');
    }
  }

  Future<void> _seed() async {
    await batch((b) {
      b.insertAll(wallets, [
        WalletsCompanion.insert(
            name: 'Cash', kind: WalletKind.cash, color: const Value('#FFDCC7')),
        WalletsCompanion.insert(
            name: 'BCA', kind: WalletKind.bank, color: const Value('#CFE6FF')),
        WalletsCompanion.insert(
            name: 'GoPay',
            kind: WalletKind.ewallet,
            color: const Value('#C9F2D0')),
        WalletsCompanion.insert(
            name: 'Dana',
            kind: WalletKind.ewallet,
            color: const Value('#E4DBFF')),
      ]);
      b.insertAll(categories, [
        CategoriesCompanion.insert(
            name: 'Makan',
            type: TxType.expense,
            icon: 'food',
            color: '#FFDCC7',
            sortOrder: const Value(1)),
        CategoriesCompanion.insert(
            name: 'Transport',
            type: TxType.expense,
            icon: 'bike',
            color: '#CFE6FF',
            sortOrder: const Value(2)),
        CategoriesCompanion.insert(
            name: 'Kos',
            type: TxType.expense,
            icon: 'home',
            color: '#E4DBFF',
            sortOrder: const Value(3)),
        CategoriesCompanion.insert(
            name: 'Kuota',
            type: TxType.expense,
            icon: 'wifi',
            color: '#C9F2D0',
            sortOrder: const Value(4)),
        CategoriesCompanion.insert(
            name: 'Nongkrong',
            type: TxType.expense,
            icon: 'coffee',
            color: '#FFD1E1',
            sortOrder: const Value(5)),
        CategoriesCompanion.insert(
            name: 'Belanja',
            type: TxType.expense,
            icon: 'bag',
            color: '#FFF1A8',
            sortOrder: const Value(6)),
        CategoriesCompanion.insert(
            name: 'Gaji',
            type: TxType.income,
            icon: 'work',
            color: '#C9F2D0',
            sortOrder: const Value(7)),
        CategoriesCompanion.insert(
            name: 'Lainnya',
            type: TxType.income,
            icon: 'plus',
            color: '#FFF1A8',
            sortOrder: const Value(8)),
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
      leftOuterJoin(
          categories, categories.id.equalsExp(transactions.categoryId)),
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

  Future<int> addTransaction(TransactionsCompanion tx) =>
      into(transactions).insert(tx);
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
  TxView(this.tx, this.category, this.wallet, [this.toWallet]);
  final Transaction tx;
  final Category? category;

  /// Dompet asal (untuk transfer) atau dompet transaksi.
  final Wallet wallet;

  /// Dompet tujuan, khusus transfer.
  final Wallet? toWallet;
}

class CategoryTotal {
  CategoryTotal(this.category, this.total);
  final Category category;
  final int total;
}
