import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

part 'database.g.dart';

// ─── Enum ────────────────────────────────────────────────────────────────
enum TxType { expense, income, transfer }

enum TxSource { manual, auto, ocr } // auto = notifikasi/clipboard/Share/Tempel, ocr = scan struk

// Nilai baru selalu ditambah DI AKHIR (intEnum menyimpan index).
enum WalletKind { cash, bank, ewallet, paylater }

/// Status draft hasil parse notifikasi (v4).
enum NotifDraftStatus { pending, saved, dismissed }

enum DebtDirection { theyOweMe, iOwe }

// ─── Tabel ───────────────────────────────────────────────────────────────
class Wallets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  IntColumn get kind => intEnum<WalletKind>()();
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  TextColumn get color => text().withDefault(const Constant('#C9F2D0'))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// Limit kredit paylater (v4), opsional; null untuk jenis lain.
  IntColumn get creditLimit => integer()
      .nullable()
      // ignore: recursive_getters
      .check(creditLimit.isBiggerThanValue(0))();

  /// Tanggal jatuh tempo tagihan paylater 1–28 (v4); null untuk jenis lain.
  IntColumn get dueDay => integer()
      .nullable()
      // ignore: recursive_getters
      .check(dueDay.isBetweenValues(1, 28))();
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
@TableIndex(name: 'idx_transactions_receipt_id', columns: {#receiptId})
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

  /// Struk asal (v5); null = bukan dari scan struk pintar. Kolom terakhir
  /// supaya sama dengan hasil `ADD COLUMN` di migrasi.
  IntColumn get receiptId => integer()
      .nullable()
      .references(Receipts, #id, onDelete: KeyAction.setNull)();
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

@TableIndex(name: 'idx_debts_receipt_id', columns: {#receiptId})
class Debts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get person => text()();
  IntColumn get direction => intEnum<DebtDirection>()();
  IntColumn get amount => integer()();
  IntColumn get paid => integer().withDefault(const Constant(0))();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get dueDate => dateTime().nullable()();

  /// Struk asal piutang split (v5); null = dicatat manual.
  IntColumn get receiptId => integer()
      .nullable()
      .references(Receipts, #id, onDelete: KeyAction.setNull)();

  /// Dompet sumber/tujuan uang pinjaman (v6); null = tidak memengaruhi
  /// saldo (perilaku lama). Tanpa aksi FK: dompet yang dirujuk dianggap
  /// terpakai (`WalletRepository.isInUse`), jadi hanya bisa diarsipkan.
  IntColumn get walletId => integer().nullable().references(Wallets, #id)();

  /// Tanggal utang/piutang dibuat (v6) = tanggal mutasi "Dipinjamkan"/
  /// "Pinjam dari" di Riwayat.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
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

  /// Dompet yang menerima/membayar cicilan (v6); null = tidak memengaruhi
  /// saldo.
  IntColumn get walletId => integer().nullable().references(Wallets, #id)();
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

/// Aplikasi yang notifikasinya dibaca + pemetaan ke dompet (v4).
class NotifSources extends Table {
  TextColumn get packageName => text()();
  TextColumn get appLabel => text()();
  IntColumn get walletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.setNull)();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {packageName};
}

/// Hasil parse notifikasi, menunggu konfirmasi user (v4).
@TableIndex(name: 'idx_notif_drafts_status', columns: {#status})
class NotifDrafts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get packageName => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  DateTimeColumn get postedAt => dateTime()();
  // Hanya expense (0) atau income (1).
  IntColumn get type => intEnum<TxType>()
      // ignore: recursive_getters
      .check(type.isBetweenValues(0, 1))();
  IntColumn get amount => integer()
      // ignore: recursive_getters
      .check(amount.isBiggerThanValue(0))();
  TextColumn get counterparty => text().nullable()();
  IntColumn get walletId => integer()
      .nullable()
      .references(Wallets, #id, onDelete: KeyAction.setNull)();
  IntColumn get categoryId => integer()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.setNull)();
  IntColumn get status =>
      intEnum<NotifDraftStatus>().withDefault(const Constant(0))();
  IntColumn get txId => integer()
      .nullable()
      .references(Transactions, #id, onDelete: KeyAction.setNull)();
  TextColumn get dedupeKey => text().unique()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Rekaman teks mentah notifikasi (mode "Rekam notifikasi", v4).
@TableIndex(name: 'idx_notif_records_posted_at', columns: {#postedAt})
class NotifRecords extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get packageName => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  DateTimeColumn get postedAt => dateTime()();
}

/// Struk hasil scan pintar (v5). Nominal int rupiah.
/// `subtotal` = Σ lineTotal item tercentang, `total` = total dicatat
/// (subtotal − discount + tax + adjustment), `receiptTotal` = TOTAL tertulis
/// di struk (null jika tak terbaca).
class Receipts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get merchant => text().withDefault(const Constant(''))();
  DateTimeColumn get purchasedAt => dateTime()();
  IntColumn get walletId => integer().references(Wallets, #id)();
  TextColumn get paymentMethod => text().nullable()();
  IntColumn get subtotal => integer()();
  IntColumn get discount => integer().withDefault(const Constant(0))();
  IntColumn get tax => integer().withDefault(const Constant(0))();

  /// PPN sudah termasuk harga → [tax] hanya tampilan, tidak dihitung.
  BoolColumn get taxIncluded => boolean().withDefault(const Constant(false))();
  IntColumn get total => integer()();
  IntColumn get receiptTotal => integer().nullable()();
  IntColumn get adjustment => integer().withDefault(const Constant(0))();
  TextColumn get photoPath => text().nullable()();
  TextColumn get rawText => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Jam belanja terbaca/diisi (v6). false = hanya tanggal; jam di
  /// [purchasedAt] tidak bermakna.
  BoolColumn get hasTime => boolean().withDefault(const Constant(false))();
}

/// Baris item struk (v5). `personName` null = untuk Saya; selain itu
/// bagiannya jadi piutang ke orang tsb.
@TableIndex(name: 'idx_receipt_items_receipt_id', columns: {#receiptId})
class ReceiptItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get receiptId =>
      integer().references(Receipts, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  IntColumn get qty => integer().withDefault(const Constant(1))();
  IntColumn get unitPrice => integer()();
  IntColumn get lineTotal => integer()();
  IntColumn get categoryId => integer()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.setNull)();
  TextColumn get personName => text().nullable()();
  BoolColumn get included => boolean().withDefault(const Constant(true))();
  BoolColumn get lowConfidence =>
      boolean().withDefault(const Constant(false))();
}

/// Memori koreksi kategori: nama item ternormalisasi → kategori terakhir
/// yang dipakai (v5).
class ItemCategoryMemory extends Table {
  TextColumn get normalizedName => text()();
  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {normalizedName};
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
  NotifSources,
  NotifDrafts,
  NotifRecords,
  Receipts,
  ReceiptItems,
  ItemCategoryMemory,
])
class AppDatabase extends _$AppDatabase {
  /// [executor] opsional, untuk test (mis. `NativeDatabase.memory()`).
  AppDatabase([QueryExecutor? executor])
      : super(executor ??
            driftDatabase(
              name: 'dompetku',
              // Hanya dipakai build web (preview di browser); file ada di web/.
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ));

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seed();
        },
        onUpgrade: (m, from, to) async {
          // PRAGMA foreign_keys diabaikan SQLite di dalam transaksi, jadi
          // dimatikan dulu di luar (perlu untuk rebuild tabel v3).
          await customStatement('PRAGMA foreign_keys = OFF');
          try {
            // Seluruh langkah upgrade atomik: gagal di mana pun (termasuk
            // pelanggaran FK) → rollback total, DB tetap di versi lama dan
            // pembukaan berikutnya mengulang migrasi dari awal.
            await transaction(() async {
              if (from < 2) await _migrateToV2(m);
              if (from < 3) await _migrateToV3(m);
              if (from < 4) await _migrateToV4(m);
              if (from < 5) await _migrateToV5(m);
              if (from < 6) await _migrateToV6(m);
              await _migrationHook('foreign_key_check');
              final broken =
                  await customSelect('PRAGMA foreign_key_check').get();
              if (broken.isNotEmpty) {
                throw StateError('Migrasi v$from → v$to: ${broken.length} '
                    'pelanggaran foreign key, dibatalkan.');
              }
              // user_version ikut di-commit bersama skema, supaya tidak ada
              // jendela "skema sudah baru tapi versi masih lama".
              await customStatement('PRAGMA user_version = $to');
            });
          } finally {
            await customStatement('PRAGMA foreign_keys = ON');
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Khusus test: dipanggil di titik-titik migrasi ([step] mis.
  /// `'v3:addColumn'`). Lempar dari sini untuk mensimulasikan app mati di
  /// tengah migrasi. Harus diset sebelum query pertama (DB dibuka lazy).
  @visibleForTesting
  Future<void> Function(String step)? debugMigrationHook;

  Future<void> _migrationHook(String step) async {
    final hook = debugMigrationHook;
    if (hook != null) await hook(step);
  }

  /// v1 → v2: tabel riwayat, tagihan rutin, settings + index transaksi.
  /// Idempoten: tabel dibuat `IF NOT EXISTS`, index hanya jika belum ada.
  Future<void> _migrateToV2(Migrator m) async {
    await m.createTable(goalDeposits);
    await m.createTable(debtPayments);
    await m.createTable(recurringBills);
    await m.createTable(settings);
    await _migrationHook('v2:tables');
    for (final index in [
      idxTransactionsDate,
      idxTransactionsWalletId,
      idxTransactionsCategoryId,
      idxGoalDepositsGoalId,
      idxDebtPaymentsDebtId,
    ]) {
      if (!await _exists('index', index.entityName)) {
        await m.createIndex(index);
      }
    }
  }

  /// v2 → v3: `categories.sort_order` (awal = id) dan CHECK(amount > 0) di
  /// transactions (butuh rebuild tabel). Dijalankan di dalam transaksi
  /// migrasi dengan FK mati; FK dicek ulang sebelum commit. Idempoten:
  /// kolom hanya ditambah (dan diisi) jika belum ada.
  Future<void> _migrateToV3(Migrator m) async {
    if (!await _hasColumn('categories', 'sort_order')) {
      await m.addColumn(categories, categories.sortOrder);
      await _migrationHook('v3:addColumn');
      await customStatement('UPDATE categories SET sort_order = id');
    }
    // Baris lama dengan nominal ≤ 0 melanggar CHECK baru dan tidak mungkin
    // dibuat lewat repository; dibuang supaya rebuild tidak gagal.
    await customStatement('DELETE FROM transactions WHERE amount <= 0');
    await _migrationHook('v3:delete');
    // alterTable menyalin data & membuat ulang index transaksi. Tabel
    // dibangun dengan definisi terbaru, jadi kolom yang baru ada di versi
    // berikutnya (receipt_id, v5) diisi NULL bila belum ada di tabel lama.
    final hasReceiptId = await _hasColumn('transactions', 'receipt_id');
    await m.alterTable(TableMigration(transactions, newColumns: [
      if (!hasReceiptId) transactions.receiptId,
    ]));
    await _migrationHook('v3:rebuild');
  }

  /// v3 → v4: dompet paylater (`credit_limit`, `due_day`; nilai enum baru
  /// `paylater` = index 3 tidak butuh perubahan data) dan tabel catat
  /// otomatis dari notifikasi. Idempoten: kolom hanya ditambah jika belum
  /// ada, tabel `IF NOT EXISTS`, index hanya jika belum ada.
  Future<void> _migrateToV4(Migrator m) async {
    // ADD COLUMN nullable + CHECK didukung SQLite; baris lama bernilai NULL
    // sehingga lolos CHECK.
    if (!await _hasColumn('wallets', 'credit_limit')) {
      await m.addColumn(wallets, wallets.creditLimit);
    }
    await _migrationHook('v4:addColumn');
    if (!await _hasColumn('wallets', 'due_day')) {
      await m.addColumn(wallets, wallets.dueDay);
    }
    await m.createTable(notifSources);
    await m.createTable(notifDrafts);
    await m.createTable(notifRecords);
    await _migrationHook('v4:tables');
    for (final index in [idxNotifDraftsStatus, idxNotifRecordsPostedAt]) {
      if (!await _exists('index', index.entityName)) {
        await m.createIndex(index);
      }
    }
  }

  /// v4 → v5: scan struk pintar — tabel `receipts`, `receipt_items`,
  /// `item_category_memory` dan kolom `receipt_id` (nullable, FK set null)
  /// di `transactions` & `debts`. Idempoten: tabel `IF NOT EXISTS`, kolom &
  /// index hanya ditambah jika belum ada. Baris lama bernilai NULL.
  Future<void> _migrateToV5(Migrator m) async {
    await m.createTable(receipts);
    await m.createTable(receiptItems);
    await m.createTable(itemCategoryMemory);
    await _migrationHook('v5:tables');
    if (!await _hasColumn('transactions', 'receipt_id')) {
      await m.addColumn(transactions, transactions.receiptId);
    }
    await _migrationHook('v5:addColumn');
    if (!await _hasColumn('debts', 'receipt_id')) {
      await m.addColumn(debts, debts.receiptId);
    }
    for (final index in [
      idxTransactionsReceiptId,
      idxDebtsReceiptId,
      idxReceiptItemsReceiptId,
    ]) {
      if (!await _exists('index', index.entityName)) {
        await m.createIndex(index);
      }
    }
    await _migrationHook('v5:indexes');
  }

  /// v5 → v6: utang/piutang bisa memengaruhi saldo dompet, kategori
  /// pengeluaran "Kebutuhan rumah" & "Lainnya", penanda jam struk.
  ///
  /// - `debts.wallet_id` + `debts.created_at`: tabel dibangun ulang (SQLite
  ///   tidak bisa `ADD COLUMN` dengan default tidak konstan). `created_at`
  ///   baris lama = tanggal struk asal → cicilan paling awal → waktu migrasi.
  ///   `wallet_id` baris lama NULL (saldo lama tidak berubah).
  /// - `debt_payments.wallet_id` (NULL untuk baris lama).
  /// - `receipts.has_time`: baris lama true bila jam lokal `purchased_at`
  ///   bukan tepat 00.00 (heuristik lama).
  /// - Kategori pengeluaran bawaan yang belum ada (lihat [_ensureV6Categories]).
  ///
  /// Idempoten: kolom hanya ditambah/diisi jika belum ada, kategori hanya
  /// jika belum ada nama yang sama.
  Future<void> _migrateToV6(Migrator m) async {
    final hasWallet = await _hasColumn('debts', 'wallet_id');
    final hasCreated = await _hasColumn('debts', 'created_at');
    if (!hasWallet || !hasCreated) {
      await m.alterTable(TableMigration(
        debts,
        newColumns: [if (!hasWallet) debts.walletId],
        columnTransformer: {
          if (!hasCreated)
            debts.createdAt: const CustomExpression<DateTime>(
                'COALESCE('
                '(SELECT r.purchased_at FROM receipts r '
                'WHERE r.id = debts.receipt_id), '
                '(SELECT MIN(p.date) FROM debt_payments p '
                'WHERE p.debt_id = debts.id), '
                "CAST(strftime('%s', 'now') AS INTEGER))"),
        },
      ));
    }
    await _migrationHook('v6:debts');
    if (!await _hasColumn('debt_payments', 'wallet_id')) {
      await m.addColumn(debtPayments, debtPayments.walletId);
    }
    if (!await _hasColumn('receipts', 'has_time')) {
      await m.addColumn(receipts, receipts.hasTime);
      await _migrationHook('v6:addColumn');
      final rows = await customSelect('SELECT id, purchased_at FROM receipts',
          readsFrom: {receipts}).get();
      for (final r in rows) {
        if (!_isMidnight(r.read<DateTime>('purchased_at'))) {
          await customStatement('UPDATE receipts SET has_time = 1 WHERE id = ?',
              [r.read<int>('id')]);
        }
      }
    }
    await _ensureV6Categories();
    await _migrationHook('v6:categories');
  }

  static bool _isMidnight(DateTime at) {
    final l = at.toLocal();
    return l.hour == 0 && l.minute == 0;
  }

  /// Kategori pengeluaran yang wajib ada sejak v6 (nama, ikon, warna).
  static const _v6Categories = [
    ('Kebutuhan rumah', 'home', '#C9F2D0'),
    ('Lainnya', 'plus', '#FFD1E1'),
  ];

  /// Tambah kategori pengeluaran [_v6Categories] yang belum ada (nama
  /// dibandingkan tanpa beda huruf besar/kecil & spasi tepi, hanya sesama
  /// pengeluaran), di urutan paling akhir.
  Future<void> _ensureV6Categories() async {
    final expense = TxType.expense.index;
    for (final (name, icon, color) in _v6Categories) {
      final found = await customSelect(
        'SELECT 1 FROM categories WHERE type = ? '
        'AND LOWER(TRIM(name)) = ? LIMIT 1',
        variables: [
          Variable.withInt(expense),
          Variable.withString(name.toLowerCase()),
        ],
      ).get();
      if (found.isNotEmpty) continue;
      await customStatement(
        'INSERT INTO categories (name, type, icon, color, sort_order) '
        'VALUES (?, ?, ?, ?, '
        '(SELECT COALESCE(MAX(sort_order), 0) + 1 FROM categories))',
        [name, expense, icon, color],
      );
    }
  }

  Future<bool> _exists(String type, String name) async {
    final rows = await customSelect(
      'SELECT 1 FROM sqlite_master WHERE type = ? AND name = ?',
      variables: [Variable.withString(type), Variable.withString(name)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<bool> _hasColumn(String table, String column) async {
    final rows = await customSelect('PRAGMA table_info($table)').get();
    return rows.any((r) => r.read<String>('name') == column);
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
    // Sama dengan hasil migrasi v6 (DB baru = DB lama yang dimigrasi).
    await _ensureV6Categories();
  }

  // ─── Query ─────────────────────────────────────────────────────────────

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

  // ─── Pemeliharaan (backup & hapus semua data) ──────────────────────────

  /// Salin isi DB ke file baru [path] secara konsisten (`VACUUM INTO`),
  /// tanpa perlu menutup DB. Untuk backup (T-15). File tujuan tidak boleh
  /// sudah ada. Jangan dipanggil di dalam transaksi.
  Future<void> exportSnapshot(String path) =>
      customStatement('VACUUM INTO ?', [path]);

  /// "Hapus semua data" (PRD §6.11): kosongkan semua tabel (termasuk
  /// settings) lalu isi ulang dompet & kategori bawaan dengan id dari 1.
  /// Atomik. PIN di secure storage tidak tersentuh (urusan services).
  Future<void> resetAllData() => transaction(() async {
        // Anak dulu supaya FK tidak dilanggar.
        final ordered = <TableInfo>[
          receiptItems,
          itemCategoryMemory,
          notifDrafts,
          notifRecords,
          notifSources,
          goalDeposits,
          debtPayments,
          recurringBills,
          budgets,
          transactions,
          goals,
          debts,
          receipts,
          categories,
          wallets,
          settings,
        ];
        // Tabel baru wajib ikut dikosongkan: daftar di atas harus lengkap.
        final missing = {for (final t in allTables) t.actualTableName}
            .difference({for (final t in ordered) t.actualTableName});
        if (missing.isNotEmpty) {
          throw StateError('resetAllData belum mengosongkan: $missing');
        }
        for (final t in ordered) {
          await delete(t).go();
        }
        if (await _exists('table', 'sqlite_sequence')) {
          await customStatement('DELETE FROM sqlite_sequence');
        }
        await _seed();
      });

  Future<int> addTransaction(TransactionsCompanion tx) =>
      into(transactions).insert(tx);
}

// ─── Model bantu ─────────────────────────────────────────────────────────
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
