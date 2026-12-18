import 'package:drift/drift.dart';

import '../budget_period.dart';
import '../business_rules.dart';
import '../database.dart';
import '../models.dart';

/// Transaksi: daftar, tambah/edit/hapus (+ urungkan), transfer, ringkasan.
class TransactionRepository {
  TransactionRepository(this._db);
  final AppDatabase _db;

  /// Alias tabel dompet untuk dompet tujuan transfer.
  late final $WalletsTable _toW = _db.alias(_db.wallets, 'to_wallet');

  // ─── Baca ──────────────────────────────────────────────────────────────

  /// Transaksi terbaru (urut tanggal terbaru) beserta kategori & dompet.
  Stream<List<TxView>> watchRecent({int limit = 5}) =>
      watchTransactions(TxFilter(limit: limit));

  /// Daftar transaksi dengan filter, cari, dan pagination (Riwayat).
  Stream<List<TxView>> watchTransactions(TxFilter filter) =>
      _query(filter).watch().map(_mapRows);

  /// Versi sekali ambil dari [watchTransactions] (mis. untuk export).
  Future<List<TxView>> getTransactions(TxFilter filter) =>
      _query(filter).get().then(_mapRows);

  /// Jumlah transaksi yang cocok dengan [filter] (limit/offset diabaikan),
  /// mis. untuk tahu masih ada halaman berikutnya di Riwayat.
  Stream<int> watchCount(TxFilter filter) {
    final t = _db.transactions;
    final count = t.id.count();
    final q = _db.selectOnly(t)
      ..join(_joins())
      ..addColumns([count])
      ..where(_where(filter));
    return q.watchSingle().map((r) => r.read(count) ?? 0);
  }

  Future<Transaction?> getById(int id) =>
      (_db.select(_db.transactions)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  /// Satu transaksi lengkap (untuk layar edit).
  Stream<TxView?> watchById(int id) {
    final q = _joined()..where(_db.transactions.id.equals(id));
    return q.watch().map((rows) {
      final list = _mapRows(rows);
      return list.isEmpty ? null : list.first;
    });
  }

  List<Join> _joins() {
    final toW = _toW;
    final t = _db.transactions;
    return [
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(t.categoryId)),
      innerJoin(_db.wallets, _db.wallets.id.equalsExp(t.walletId)),
      leftOuterJoin(toW, toW.id.equalsExp(t.toWalletId)),
    ];
  }

  JoinedSelectStatement<HasResultSet, dynamic> _joined() =>
      _db.select(_db.transactions).join(_joins());

  Expression<bool> _where(TxFilter f) {
    final t = _db.transactions;
    final toW = _toW;
    Expression<bool> cond = const Constant(true);
    if (f.type != null) cond = cond & t.type.equalsValue(f.type);
    if (f.source != null) cond = cond & t.source.equalsValue(f.source);
    if (f.walletId != null) {
      cond = cond &
          (t.walletId.equals(f.walletId!) | t.toWalletId.equals(f.walletId!));
    }
    if (f.categoryId != null) cond = cond & t.categoryId.equals(f.categoryId!);
    if (f.from != null) cond = cond & t.date.isBiggerOrEqualValue(f.from!);
    if (f.to != null) cond = cond & t.date.isSmallerThanValue(f.to!);
    final query = f.query.trim();
    if (query.isNotEmpty) {
      // Kata kunci dicari apa adanya: %, _ dan \ di-escape.
      final pattern = '%${escapeLike(query)}%';
      Expression<bool> like(GeneratedColumn<String> c) =>
          c.like(pattern, escapeChar: r'\');
      cond = cond &
          (like(t.note) |
              like(_db.categories.name) |
              like(_db.wallets.name) |
              like(toW.name));
    }
    return cond;
  }

  JoinedSelectStatement<HasResultSet, dynamic> _query(TxFilter f) {
    final t = _db.transactions;
    return _joined()
      ..where(_where(f))
      ..orderBy([OrderingTerm.desc(t.date), OrderingTerm.desc(t.id)])
      ..limit(f.limit, offset: f.offset);
  }

  List<TxView> _mapRows(List<TypedResult> rows) => rows
      .map((r) => TxView(
            r.readTable(_db.transactions),
            r.readTableOrNull(_db.categories),
            r.readTable(_db.wallets),
            r.readTableOrNull(_toW),
          ))
      .toList();

  /// Pemasukan & pengeluaran satu bulan (transfer tidak dihitung).
  Stream<MonthSummary> watchMonthSummary(DateTime month) {
    final range = monthRange(month);
    return watchRangeSummary(range.start, range.end);
  }

  /// Pemasukan/pengeluaran periode budget [period] (transfer tidak dihitung).
  Stream<MonthSummary> watchPeriodSummary(BudgetPeriod period) =>
      watchRangeSummary(period.start, period.endExclusive);

  /// Pemasukan/pengeluaran di rentang [start, end) (transfer tidak dihitung).
  Stream<MonthSummary> watchRangeSummary(DateTime start, DateTime end) {
    final t = _db.transactions;
    final range = (start: start, end: end);
    final total = t.amount.sum();
    final q = _db.selectOnly(t)
      ..addColumns([t.type, total])
      ..where(t.date.isBiggerOrEqualValue(range.start) &
          t.date.isSmallerThanValue(range.end) &
          t.type.isInValues([TxType.income, TxType.expense]))
      ..groupBy([t.type]);
    return q.watch().map((rows) {
      var income = 0;
      var expense = 0;
      for (final r in rows) {
        final type = t.type.converter.fromSql(r.read(t.type)!);
        final sum = r.read(total) ?? 0;
        if (type == TxType.income) income = sum;
        if (type == TxType.expense) expense = sum;
      }
      return MonthSummary(income: income, expense: expense);
    });
  }

  /// Total pengeluaran per kategori di satu bulan (urut terbesar).
  Stream<List<CategoryTotal>> watchExpenseByCategory(DateTime month) =>
      _db.watchExpenseByCategory(month);

  /// Jendela baca streak (hari ke belakang dari hari ini).
  static const streakWindowDays = 400;

  /// Streak hari berturut-turut yang punya transaksi (PRD §5).
  /// [today] dipanggil ulang tiap kali data berubah.
  ///
  /// Hanya membaca [streakWindowDays] hari terakhir (pakai index tanggal).
  /// Jika streak menyentuh batas jendela, dihitung ulang dari seluruh data
  /// supaya streak > 400 hari tetap benar. Pengelompokan per hari tetap di
  /// Dart ([computeStreak], toLocal) agar konsisten dengan aturan bisnis.
  Stream<int> watchStreak(DateTime Function() today) {
    final start = today().toLocal();
    final from =
        DateTime(start.year, start.month, start.day - streakWindowDays);
    return _streakDates(from).watch().asyncMap((dates) async {
      final now = today();
      final streak = computeStreak(dates, now);
      if (streak < streakWindowDays) return streak;
      return computeStreak(await _streakDates(null).get(), now);
    });
  }

  /// Tanggal transaksi unik sejak [from] (null = semua).
  Selectable<DateTime> _streakDates(DateTime? from) {
    final t = _db.transactions;
    final q = _db.selectOnly(t, distinct: true)..addColumns([t.date]);
    if (from != null) q.where(t.date.isBiggerOrEqualValue(from));
    return q.map((r) => r.read(t.date)!);
  }

  // ─── Tulis ─────────────────────────────────────────────────────────────

  /// Tambah pengeluaran/pemasukan/transfer. Mengembalikan id baru.
  /// Lempar [TxValidationException] jika data tidak valid.
  Future<int> add({
    required TxType type,
    required int amount,
    required int walletId,
    int? toWalletId,
    int? categoryId,
    String note = '',
    DateTime? date,
    TxSource source = TxSource.manual,
  }) =>
      _db.transaction(() async {
        await _validate(
          type: type,
          amount: amount,
          walletId: walletId,
          toWalletId: toWalletId,
          categoryId: categoryId,
        );
        final isTransfer = type == TxType.transfer;
        return _db.into(_db.transactions).insert(TransactionsCompanion.insert(
              type: type,
              amount: amount,
              walletId: walletId,
              toWalletId: Value(isTransfer ? toWalletId : null),
              categoryId: Value(isTransfer ? null : categoryId),
              note: Value(note.trim()),
              date: date ?? DateTime.now(),
              source: Value(source),
            ));
      });

  /// Transfer antar dompet: keluar dari [fromWalletId], masuk ke [toWalletId].
  Future<int> transfer({
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    String note = '',
    DateTime? date,
  }) =>
      add(
        type: TxType.transfer,
        amount: amount,
        walletId: fromWalletId,
        toWalletId: toWalletId,
        note: note,
        date: date,
      );

  /// Simpan hasil edit (seluruh baris). Lempar [TxValidationException]
  /// jika data tidak valid, [ReceiptLinkedException] jika transaksi bagian
  /// dari struk.
  ///
  /// Dompet yang sudah diarsipkan tetap boleh dipakai jika memang dompet
  /// lama transaksi ini (edit transaksi lama); memindahkan ke dompet arsip
  /// lain ditolak.
  Future<void> update(Transaction tx) => _db.transaction(() async {
        final old = await getById(tx.id);
        if (old == null) {
          throw const TxValidationException('Transaksinya sudah nggak ada.');
        }
        _guardReceipt(old);
        await _validate(
          type: tx.type,
          amount: tx.amount,
          walletId: tx.walletId,
          toWalletId: tx.toWalletId,
          categoryId: tx.categoryId,
          archivedOk: {
            old.walletId,
            if (old.toWalletId != null) old.toWalletId!
          },
        );
        final isTransfer = tx.type == TxType.transfer;
        final clean = tx.copyWith(
          toWalletId: Value(isTransfer ? tx.toWalletId : null),
          categoryId: Value(isTransfer ? null : tx.categoryId),
          note: tx.note.trim(),
          // Tautan struk tidak bisa dipasang dari sini.
          receiptId: const Value(null),
        );
        final ok = await _db.update(_db.transactions).replace(clean);
        if (!ok) {
          throw const TxValidationException('Transaksinya sudah nggak ada.');
        }
      });

  /// Hapus permanen. Mengembalikan baris yang dihapus (null jika tidak ada)
  /// supaya bisa dipulihkan dengan [restore] untuk tombol "Urungkan".
  /// Lempar [ReceiptLinkedException] jika transaksi bagian dari struk.
  Future<Transaction?> delete(int id) => _db.transaction(() async {
        final tx = await getById(id);
        if (tx == null) return null;
        _guardReceipt(tx);
        await (_db.delete(_db.transactions)..where((t) => t.id.equals(id)))
            .go();
        return tx;
      });

  /// Transaksi bagian dari struk hanya boleh diubah/dihapus lewat
  /// ReceiptRepository (yang menulis langsung ke DB, tidak lewat sini).
  static void _guardReceipt(Transaction tx) {
    final receiptId = tx.receiptId;
    if (receiptId != null) {
      throw ReceiptLinkedException.transaction(receiptId);
    }
  }

  /// Pulihkan transaksi hasil [delete] (id & createdAt sama seperti semula).
  Future<void> restore(Transaction tx) =>
      _db.into(_db.transactions).insert(tx, mode: InsertMode.insertOrReplace);

  /// Escape karakter khusus LIKE (`\`, `%`, `_`) dengan escape `\`.
  static String escapeLike(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  /// Cek aturan transaksi. [archivedOk] = id dompet arsip yang tetap boleh
  /// dipakai (dompet lama saat edit).
  Future<void> _validate({
    required TxType type,
    required int amount,
    required int walletId,
    int? toWalletId,
    int? categoryId,
    Set<int> archivedOk = const {},
  }) async {
    if (amount <= 0) {
      throw const TxValidationException('Nominalnya masih nol, isi dulu ya.');
    }
    if (type == TxType.transfer) {
      if (toWalletId == null) {
        throw const TxValidationException('Pilih dompet tujuan dulu.');
      }
      if (toWalletId == walletId) {
        throw const TxValidationException(
            'Dompet asal dan tujuan nggak boleh sama.');
      }
    }

    Future<void> checkWallet(int id, {required bool isTarget}) async {
      final w = await (_db.select(_db.wallets)..where((w) => w.id.equals(id)))
          .getSingleOrNull();
      if (w == null) {
        throw TxValidationException(isTarget
            ? 'Dompet tujuannya nggak ketemu, pilih yang lain ya.'
            : 'Dompetnya nggak ketemu, pilih yang lain ya.');
      }
      if (w.archived && !archivedOk.contains(id)) {
        throw TxValidationException(
            'Dompet "${w.name}" sudah diarsipkan, pilih dompet lain ya.');
      }
    }

    await checkWallet(walletId, isTarget: false);
    if (type == TxType.transfer) {
      await checkWallet(toWalletId!, isTarget: true);
      return; // transfer selalu tanpa kategori (diabaikan saat simpan)
    }

    if (categoryId == null) return;
    final cat = await (_db.select(_db.categories)
          ..where((c) => c.id.equals(categoryId)))
        .getSingleOrNull();
    if (cat == null) {
      throw const TxValidationException(
          'Kategorinya sudah nggak ada, pilih yang lain ya.');
    }
    if (cat.type != type) {
      throw TxValidationException(type == TxType.expense
          ? '"${cat.name}" itu kategori pemasukan, pilih kategori pengeluaran ya.'
          : '"${cat.name}" itu kategori pengeluaran, pilih kategori pemasukan ya.');
    }
  }
}
