import 'package:drift/drift.dart';

import '../../core/utils/format.dart';
import '../database.dart';
import '../models.dart';
import '../receipt_rules.dart';

export '../receipt_rules.dart';

// ─── Model ───────────────────────────────────────────────────────────────

/// Semua baris yang terhapus bersama satu struk, persis (termasuk id),
/// untuk tombol "Urungkan" ([ReceiptRepository.restoreReceipt]).
class ReceiptSnapshot {
  const ReceiptSnapshot({
    required this.receipt,
    required this.items,
    required this.transactions,
    required this.debts,
    required this.debtPayments,
  });
  final Receipt receipt;
  final List<ReceiptItem> items;
  final List<Transaction> transactions;
  final List<Debt> debts;

  /// Cicilan piutang struk (ikut terhapus lewat FK cascade).
  final List<DebtPayment> debtPayments;

  /// Path foto struk; hapus filenya hanya setelah jendela undo lewat.
  String? get photoPath => receipt.photoPath;
}

/// Isi layar Detail Struk.
class ReceiptDetail {
  const ReceiptDetail({
    required this.receipt,
    required this.items,
    required this.transactions,
    required this.debts,
    this.wallet,
  });
  final Receipt receipt;

  /// Semua item (termasuk yang tidak dicentang), urut id.
  final List<ReceiptItem> items;

  /// Transaksi pengeluaran per kategori (dengan kategori & dompet).
  final List<TxView> transactions;

  /// Piutang hasil split.
  final List<DebtView> debts;
  final Wallet? wallet;

  int get id => receipt.id;

  /// Total dicatat (= Σ transaksi + Σ piutang saat disimpan).
  int get totalRecorded => receipt.total;

  /// Total aktual saat ini: Σ transaksi + Σ nominal piutang struk ini.
  int get actualTotal =>
      transactions.fold<int>(0, (a, t) => a + t.tx.amount) +
      debts.fold<int>(0, (a, d) => a + d.debt.amount);

  /// Uang yang benar-benar keluar dari dompet struk: Σ transaksi + Σ
  /// piutang yang memakai dompet struk (piutang lama tanpa dompet, sebelum
  /// v6, tidak memengaruhi saldo jadi tidak dihitung).
  int get walletOutflow =>
      transactions.fold<int>(0, (a, t) => a + t.tx.amount) +
      debts
          .where((d) => d.debt.walletId == receipt.walletId)
          .fold<int>(0, (a, d) => a + d.debt.amount);

  /// True bila [actualTotal] ≠ total struk (data lama yang sempat diubah
  /// di luar modul struk).
  bool get outOfSync => actualTotal != receipt.total;
  List<ReceiptItem> get includedItems =>
      items.where((i) => i.included).toList();
}

/// Hasil alokasi sebelum simpan, untuk ringkasan "Jadi N transaksi per
/// kategori + piutang X Rp Y".
class ReceiptPreview {
  const ReceiptPreview({required this.totals, required this.buckets});
  final ReceiptTotals totals;
  final List<ReceiptBucket> buckets;

  /// Bucket transaksi pengeluaran (per kategori).
  List<ReceiptBucket> get categoryBuckets =>
      buckets.where((b) => !b.isDebt).toList();

  /// Bucket piutang (per orang).
  List<ReceiptBucket> get debtBuckets =>
      buckets.where((b) => b.isDebt).toList();
  int get transactionCount => categoryBuckets.length;
  int get expenseTotal => categoryBuckets.fold(0, (a, b) => a + b.amount);
  int get debtTotal => debtBuckets.fold(0, (a, b) => a + b.amount);
}

// ─── Repository ──────────────────────────────────────────────────────────

/// Scan struk pintar: simpan struk sebagai transaksi per kategori +
/// piutang, ubah, hapus (+ urungkan), detail, saran kategori.
class ReceiptRepository {
  ReceiptRepository(this._db, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;
  final AppDatabase _db;
  final DateTime Function() _clock;

  // ─── Simpan ────────────────────────────────────────────────────────────

  /// Hitung bucket alokasi dari [d] tanpa menyimpan.
  ReceiptPreview preview(ReceiptDraft d) => ReceiptPreview(
        totals: d.totals,
        buckets: _allocate(d),
      );

  List<ReceiptBucket> _allocate(ReceiptDraft d) => allocateReceipt(
        items: d.items,
        discount: d.discount,
        tax: d.tax,
        taxIncluded: d.taxIncluded,
        adjustment: d.adjustment,
      );

  /// Simpan struk: 1 transaksi pengeluaran per kategori (source ocr) + 1
  /// piutang per orang, semua dalam satu transaksi DB. Mengembalikan id
  /// struk.
  ///
  /// [replaceReceiptId] (mode "Ubah"): transaksi, item & piutang lama
  /// diganti; id struk tetap. Piutang lama yang sudah dicicil dipertahankan
  /// (nominalnya diperbarui, tidak boleh di bawah yang sudah dibayar).
  /// Lempar [InvalidInputException] jika data tidak valid.
  Future<int> saveReceipt(ReceiptDraft d, {int? replaceReceiptId}) =>
      _db.transaction(() async {
        Receipt? old;
        if (replaceReceiptId != null) {
          old = await _getReceipt(replaceReceiptId);
          if (old == null) {
            throw const InvalidInputException(
                'Struknya sudah nggak ada, mungkin barusan dihapus.');
          }
        }
        await _validate(d, oldWalletId: old?.walletId);
        final totals = d.totals;
        final buckets = _allocate(d);
        final merchant = d.merchant.trim();

        final receiptRow = ReceiptsCompanion(
          merchant: Value(merchant),
          purchasedAt: Value(d.purchasedAt),
          hasTime: Value(d.hasTime),
          walletId: Value(d.walletId),
          paymentMethod: Value(_blankToNull(d.paymentMethod)),
          subtotal: Value(totals.itemsTotal),
          discount: Value(d.discount),
          tax: Value(d.tax),
          taxIncluded: Value(d.taxIncluded),
          total: Value(totals.totalRecorded),
          receiptTotal: Value(d.receiptTotal),
          adjustment: Value(d.adjustment),
          photoPath: Value(_blankToNull(d.photoPath)),
          rawText: Value(d.rawText),
        );

        final int id;
        final pending = List<ReceiptBucket>.of(buckets);
        // Struk lama (sebelum v6) yang piutangnya belum ber-dompet tetap
        // tanpa dompet saat diubah: saldo tidak berubah retroaktif.
        final debtWalletId =
            old != null && await _isLegacyDebtReceipt(old.id) ? null : d.walletId;
        if (old != null) {
          id = old.id;
          await _replaceOldDebts(old, d, merchant, pending, debtWalletId);
          await (_db.delete(_db.transactions)
                ..where((t) => t.receiptId.equals(id)))
              .go();
          await (_db.delete(_db.receiptItems)
                ..where((i) => i.receiptId.equals(id)))
              .go();
          await (_db.update(_db.receipts)..where((r) => r.id.equals(id)))
              .write(receiptRow);
        } else {
          id = await _db.into(_db.receipts).insert(receiptRow);
        }

        await _db.batch((b) {
          b.insertAll(_db.receiptItems, [
            for (final i in d.items)
              ReceiptItemsCompanion.insert(
                receiptId: id,
                name: i.name.trim(),
                qty: Value(i.qty),
                unitPrice: i.unitPrice,
                lineTotal: i.lineTotal,
                categoryId: Value(i.categoryId),
                personName: Value(i.person),
                included: Value(i.included),
                lowConfidence: Value(i.lowConfidence),
              ),
          ]);
          for (final bucket in pending) {
            if (bucket.isDebt) {
              b.insert(
                  _db.debts,
                  DebtsCompanion.insert(
                    person: bucket.personName!,
                    direction: DebtDirection.theyOweMe,
                    amount: bucket.amount,
                    note: Value(_debtNote(merchant, bucket)),
                    receiptId: Value(id),
                    // Piutang struk dibayar dari dompet struk (v6).
                    walletId: Value(debtWalletId),
                    createdAt: Value(d.purchasedAt),
                  ));
            } else {
              b.insert(
                  _db.transactions,
                  TransactionsCompanion.insert(
                    type: TxType.expense,
                    amount: bucket.amount,
                    walletId: d.walletId,
                    categoryId: Value(bucket.categoryId),
                    note: Value(bucket.itemNames.join(', ')),
                    date: d.purchasedAt,
                    source: const Value(TxSource.ocr),
                    receiptId: Value(id),
                  ));
            }
          }
        });

        for (final i in d.items) {
          if (i.included && i.categoryId != null) {
            await rememberCategory(i.name, i.categoryId!);
          }
        }
        return id;
      });

  /// Piutang lama struk [old]: yang belum dicicil dihapus; yang sudah
  /// dicicil dipertahankan & di-update dari bucket orang yang sama (bucket
  /// itu dikeluarkan dari [pending]).
  ///
  /// Orang dicocokkan lewat nama di item struk lama (`person_name` saat
  /// disimpan), bukan `debts.person` saat ini, supaya nama yang sudah
  /// diganti di modul Utang tidak membuat Ubah gagal. Nama dari Utang tetap
  /// dipertahankan (piutang yang dibuat ulang pun memakai nama itu).
  Future<void> _replaceOldDebts(Receipt old, ReceiptDraft d, String merchant,
      List<ReceiptBucket> pending, int? debtWalletId) async {
    final oldDebts = await (_db.select(_db.debts)
          ..where((x) => x.receiptId.equals(old.id))
          ..orderBy([(x) => OrderingTerm.asc(x.id)]))
        .get();
    if (oldDebts.isEmpty) return;
    final origin = await _originalDebtKeys(old, oldDebts);
    // Kunci orang (item lama) → nama di Utang, untuk piutang yang dibuat
    // ulang.
    final renamed = <String, String>{};
    for (final debt in oldDebts) {
      final key = origin[debt.id];
      if (key != null && debt.person.trim().toLowerCase() != key) {
        renamed[key] = debt.person.trim();
      }
      if (debt.paid <= 0) {
        await (_db.delete(_db.debts)..where((x) => x.id.equals(debt.id))).go();
        continue;
      }
      final index = key == null
          ? -1
          : pending.indexWhere(
              (b) => b.isDebt && b.personName!.toLowerCase() == key);
      if (index < 0) {
        throw InvalidInputException(
            'Piutang ${debt.person} udah dicicil ${rupiah(debt.paid)}, jadi '
            'bagiannya nggak bisa dihapus dari struk ini.');
      }
      final bucket = pending.removeAt(index);
      if (bucket.amount < debt.paid) {
        throw InvalidInputException(
            'Bagian ${debt.person} jadi ${rupiah(bucket.amount)}, padahal '
            'udah dicicil ${rupiah(debt.paid)}. Nggak boleh kurang dari itu ya.');
      }
      await (_db.update(_db.debts)..where((x) => x.id.equals(debt.id)))
          .write(DebtsCompanion(
        amount: Value(bucket.amount),
        note: Value(_debtNote(merchant, bucket)),
        // Ikut dompet & tanggal struk terbaru (struk lama tanpa dompet tetap
        // tanpa dompet, lihat [_isLegacyDebtReceipt]).
        walletId: Value(debtWalletId),
        createdAt: Value(d.purchasedAt),
      ));
    }
    // Piutang yang dibuat ulang tetap memakai nama dari Utang.
    for (var i = 0; i < pending.length; i++) {
      final b = pending[i];
      final name = b.isDebt ? renamed[b.personName!.toLowerCase()] : null;
      if (name != null) pending[i] = b.withPersonName(name);
    }
  }

  /// Kunci orang asal (nama item lama, huruf kecil) per id piutang [debts]
  /// struk [old]. Urutan cocok: nama piutang = nama item → catatan piutang
  /// = catatan bucket lama → satu-satunya sisa. Yang tidak bisa dipastikan
  /// tidak dimasukkan.
  Future<Map<int, String>> _originalDebtKeys(
      Receipt old, List<Debt> debts) async {
    final oldBuckets = allocateReceipt(
      items: (await _items(old.id)).map(_itemDraft),
      discount: old.discount,
      tax: old.tax,
      taxIncluded: old.taxIncluded,
      adjustment: old.adjustment,
    ).where((b) => b.isDebt).toList();
    final free = {for (final b in oldBuckets) b.personName!.toLowerCase(): b};
    final result = <int, String>{};
    final rest = <Debt>[];
    for (final d in debts) {
      final key = d.person.trim().toLowerCase();
      if (free.remove(key) != null) {
        result[d.id] = key;
      } else {
        rest.add(d);
      }
    }
    for (final d in List.of(rest)) {
      final hit = free.entries
          .where((e) => _debtNote(old.merchant, e.value) == d.note)
          .firstOrNull;
      if (hit != null) {
        result[d.id] = hit.key;
        free.remove(hit.key);
        rest.remove(d);
      }
    }
    if (rest.length == 1 && free.length == 1) {
      result[rest.single.id] = free.keys.single;
    }
    return result;
  }

  /// True jika struk [receiptId] punya piutang dan semuanya tanpa dompet
  /// (struk dari sebelum v6). Piutangnya tetap tanpa dompet saat struk
  /// diubah, supaya saldo lama tidak berubah diam-diam.
  Future<bool> _isLegacyDebtReceipt(int receiptId) async {
    final debts = await (_db.select(_db.debts)
          ..where((x) => x.receiptId.equals(receiptId)))
        .get();
    return debts.isNotEmpty && debts.every((x) => x.walletId == null);
  }

  /// Id struk tanpa jam (`has_time` false), realtime; untuk menyembunyikan
  /// jam di Riwayat.
  Stream<Set<int>> watchUntimedReceiptIds() =>
      (_db.selectOnly(_db.receipts)
            ..addColumns([_db.receipts.id])
            ..where(_db.receipts.hasTime.equals(false)))
          .watch()
          .map((rows) => {for (final r in rows) r.read(_db.receipts.id)!});

  static ReceiptItemDraft _itemDraft(ReceiptItem i) => ReceiptItemDraft(
        name: i.name,
        qty: i.qty,
        unitPrice: i.unitPrice,
        lineTotal: i.lineTotal,
        categoryId: i.categoryId,
        personName: i.personName,
        included: i.included,
        lowConfidence: i.lowConfidence,
      );

  static String _debtNote(String merchant, ReceiptBucket b) =>
      'Struk ${merchant.isEmpty ? 'belanja' : merchant}: '
      '${b.itemNames.join(', ')}';

  static String? _blankToNull(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  Future<void> _validate(ReceiptDraft d, {int? oldWalletId}) async {
    final included = d.items.where((i) => i.included).toList();
    if (included.isEmpty) {
      throw const InvalidInputException('Centang minimal satu item dulu ya.');
    }
    if (d.discount < 0 || d.tax < 0) {
      throw const InvalidInputException('Diskon dan pajak nggak boleh minus.');
    }
    for (final i in d.items) {
      if (i.name.trim().isEmpty) {
        throw const InvalidInputException('Ada item yang belum dikasih nama.');
      }
      if (i.qty <= 0) {
        throw InvalidInputException('Jumlah "${i.name.trim()}" minimal 1 ya.');
      }
      if (i.lineTotal < 0 || i.unitPrice < 0) {
        throw InvalidInputException(
            'Harga "${i.name.trim()}" nggak boleh minus.');
      }
    }
    if (d.totals.totalRecorded <= 0) {
      throw const InvalidInputException(
          'Total yang dicatat masih nol, cek lagi harga itemnya ya.');
    }

    final wallet = await (_db.select(_db.wallets)
          ..where((w) => w.id.equals(d.walletId)))
        .getSingleOrNull();
    if (wallet == null) {
      throw const InvalidInputException(
          'Dompetnya nggak ketemu, pilih yang lain ya.');
    }
    if (wallet.archived && wallet.id != oldWalletId) {
      throw InvalidInputException(
          'Dompet "${wallet.name}" sudah diarsipkan, pilih dompet lain ya.');
    }

    final categoryIds = {
      for (final i in included)
        if (i.person == null) i.categoryId,
    };
    if (categoryIds.contains(null)) {
      throw const InvalidInputException(
          'Masih ada item yang belum dikasih kategori.');
    }
    final cats = await (_db.select(_db.categories)
          ..where((c) => c.id.isIn(categoryIds.cast<int>())))
        .get();
    for (final id in categoryIds) {
      final cat = cats.where((c) => c.id == id).firstOrNull;
      if (cat == null) {
        throw const InvalidInputException(
            'Ada kategori yang sudah nggak ada, pilih yang lain ya.');
      }
      if (cat.type != TxType.expense) {
        throw InvalidInputException(
            '"${cat.name}" itu kategori pemasukan, pilih kategori '
            'pengeluaran ya.');
      }
    }
  }

  // ─── Hapus & urungkan ──────────────────────────────────────────────────

  /// Hapus struk + item + transaksi + piutang (beserta cicilannya) dalam
  /// satu transaksi DB. Mengembalikan semua baris yang terhapus untuk
  /// [restoreReceipt]; null jika struk tidak ada. File foto TIDAK dihapus
  /// di sini (urusan UI setelah jendela undo lewat).
  Future<ReceiptSnapshot?> deleteReceipt(int id) => _db.transaction(() async {
        final receipt = await _getReceipt(id);
        if (receipt == null) return null;
        final items = await _items(id);
        final txs = await (_db.select(_db.transactions)
              ..where((t) => t.receiptId.equals(id))
              ..orderBy([(t) => OrderingTerm.asc(t.id)]))
            .get();
        final debts = await (_db.select(_db.debts)
              ..where((x) => x.receiptId.equals(id))
              ..orderBy([(x) => OrderingTerm.asc(x.id)]))
            .get();
        final payments = debts.isEmpty
            ? <DebtPayment>[]
            : await (_db.select(_db.debtPayments)
                  ..where((p) => p.debtId.isIn(debts.map((x) => x.id)))
                  ..orderBy([(p) => OrderingTerm.asc(p.id)]))
                .get();

        await (_db.delete(_db.transactions)
              ..where((t) => t.receiptId.equals(id)))
            .go();
        await (_db.delete(_db.debts)..where((x) => x.receiptId.equals(id)))
            .go();
        await (_db.delete(_db.receipts)..where((r) => r.id.equals(id))).go();
        return ReceiptSnapshot(
          receipt: receipt,
          items: items,
          transactions: txs,
          debts: debts,
          debtPayments: payments,
        );
      });

  /// Pulihkan hasil [deleteReceipt] persis (id sama).
  Future<void> restoreReceipt(ReceiptSnapshot s) => _db.transaction(() async {
        await _db.into(_db.receipts).insert(s.receipt);
        await _db.batch((b) {
          b.insertAll(_db.receiptItems, s.items);
          b.insertAll(_db.transactions, s.transactions);
          b.insertAll(_db.debts, s.debts);
          b.insertAll(_db.debtPayments, s.debtPayments);
        });
      });

  // ─── Baca ──────────────────────────────────────────────────────────────

  /// Detail struk (realtime); null jika struk tidak ada/terhapus.
  Stream<ReceiptDetail?> watchReceiptDetail(int id) => _db
      .customSelect('SELECT 1', readsFrom: {
        _db.receipts,
        _db.receiptItems,
        _db.transactions,
        _db.debts,
        _db.categories,
        _db.wallets,
      })
      .watch()
      .asyncMap((_) => getReceiptDetail(id));

  /// Versi sekali ambil dari [watchReceiptDetail].
  Future<ReceiptDetail?> getReceiptDetail(int id) async {
    final receipt = await _getReceipt(id);
    if (receipt == null) return null;
    final t = _db.transactions;
    final txRows = await (_db.select(t).join([
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(t.categoryId)),
      innerJoin(_db.wallets, _db.wallets.id.equalsExp(t.walletId)),
    ])
          ..where(t.receiptId.equals(id))
          ..orderBy([OrderingTerm.desc(t.amount), OrderingTerm.asc(t.id)]))
        .get();
    final debts = await (_db.select(_db.debts)
          ..where((x) => x.receiptId.equals(id))
          ..orderBy([(x) => OrderingTerm.asc(x.id)]))
        .get();
    final wallet = await (_db.select(_db.wallets)
          ..where((w) => w.id.equals(receipt.walletId)))
        .getSingleOrNull();
    return ReceiptDetail(
      receipt: receipt,
      items: await _items(id),
      transactions: [
        for (final r in txRows)
          TxView(r.readTable(t), r.readTableOrNull(_db.categories),
              r.readTable(_db.wallets)),
      ],
      debts: debts.map(DebtView.new).toList(),
      wallet: wallet,
    );
  }

  /// Draft dari struk tersimpan, untuk tombol "Ubah". Simpan ulang dengan
  /// `saveReceipt(draft, replaceReceiptId: draft.id)`.
  Future<ReceiptDraft?> loadDraft(int id) async {
    final r = await _getReceipt(id);
    if (r == null) return null;
    final items = await _items(id);
    return ReceiptDraft(
      id: r.id,
      merchant: r.merchant,
      purchasedAt: r.purchasedAt,
      hasTime: r.hasTime,
      walletId: r.walletId,
      paymentMethod: r.paymentMethod,
      items: [for (final i in items) _itemDraft(i)],
      discount: r.discount,
      tax: r.tax,
      taxIncluded: r.taxIncluded,
      receiptTotal: r.receiptTotal,
      adjustment: r.adjustment,
      photoPath: r.photoPath,
      rawText: r.rawText,
    );
  }

  Future<Receipt?> _getReceipt(int id) =>
      (_db.select(_db.receipts)..where((r) => r.id.equals(id)))
          .getSingleOrNull();

  Future<List<ReceiptItem>> _items(int receiptId) =>
      (_db.select(_db.receiptItems)
            ..where((i) => i.receiptId.equals(receiptId))
            ..orderBy([(i) => OrderingTerm.asc(i.id)]))
          .get();

  // ─── Saran ─────────────────────────────────────────────────────────────

  /// Saran kategori pengeluaran untuk [itemName]: memori koreksi →
  /// kamus kata kunci → kategori pengeluaran "Lainnya" → kategori
  /// pengeluaran pertama (sortOrder). Null hanya jika tidak ada kategori
  /// pengeluaran.
  Future<int?> suggestCategory(String itemName) async =>
      (await suggestCategories([itemName])).single;

  /// Versi banyak item sekaligus dari [suggestCategory] (urutan sama).
  Future<List<int?>> suggestCategories(List<String> itemNames) async {
    final expense = await (_db.select(_db.categories)
          ..where((c) => c.type.equalsValue(TxType.expense))
          ..orderBy([
            (c) => OrderingTerm.asc(c.sortOrder),
            (c) => OrderingTerm.asc(c.id),
          ]))
        .get();
    if (expense.isEmpty) return [for (final _ in itemNames) null];
    final expenseIds = {for (final c in expense) c.id};
    final keys = {for (final n in itemNames) normalizeItemName(n)}..remove('');
    final memory = keys.isEmpty
        ? <ItemCategoryMemoryData>[]
        : await (_db.select(_db.itemCategoryMemory)
              ..where((m) => m.normalizedName.isIn(keys)))
            .get();
    final remembered = {
      for (final m in memory)
        if (expenseIds.contains(m.categoryId)) m.normalizedName: m.categoryId,
    };
    final fallback = expense
            .where((c) => c.name.trim().toLowerCase() == 'lainnya')
            .firstOrNull
            ?.id ??
        expense.first.id;
    return [
      for (final n in itemNames)
        remembered[normalizeItemName(n)] ??
            matchCategoryByKeyword(n, expense) ??
            fallback,
    ];
  }

  /// Ingat koreksi kategori: nama item ternormalisasi → [categoryId]
  /// (yang terakhir menang). Nama yang kosong setelah dinormalisasi
  /// diabaikan. Dipanggil otomatis oleh [saveReceipt].
  Future<void> rememberCategory(String itemName, int categoryId) async {
    final key = normalizeItemName(itemName);
    if (key.isEmpty) return;
    await _db.into(_db.itemCategoryMemory).insertOnConflictUpdate(
        ItemCategoryMemoryCompanion.insert(
            normalizedName: key, categoryId: categoryId, updatedAt: _clock()));
  }

  /// Nama unik orang di piutang ("orang utang ke kamu"), terbaru dulu,
  /// tanpa beda huruf besar/kecil (ejaan terbaru dipakai).
  Future<List<String>> debtorNames() => _debtorQuery().get().then(_uniqueNames);

  /// Versi realtime dari [debtorNames].
  Stream<List<String>> watchDebtorNames() =>
      _debtorQuery().watch().map(_uniqueNames);

  Selectable<String> _debtorQuery() => (_db.select(_db.debts)
        ..where((x) => x.direction.equalsValue(DebtDirection.theyOweMe))
        ..orderBy([(x) => OrderingTerm.desc(x.id)]))
      .map((x) => x.person.trim());

  static List<String> _uniqueNames(List<String> names) {
    final seen = <String>{};
    return [
      for (final n in names)
        if (n.isNotEmpty && seen.add(n.toLowerCase())) n,
    ];
  }

  /// Dompet bawaan untuk struk dengan metode bayar [paymentMethod]
  /// (lihat [matchWalletForPayment]): cocok nama → [defaultWalletId] bila
  /// aktif → dompet aktif pertama non-paylater. Null jika tidak ada dompet
  /// aktif.
  Future<int?> suggestWallet(String? paymentMethod,
      {int? defaultWalletId}) async {
    final wallets = await _db.select(_db.wallets).get();
    return matchWalletForPayment(paymentMethod, wallets,
        defaultWalletId: defaultWalletId);
  }
}
