import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';
import 'transaction_repository.dart';

/// Catat otomatis dari notifikasi (PRD §7.1): sumber aplikasi + pemetaan
/// dompet, draft hasil parse (menunggu konfirmasi), dan rekaman teks mentah.
///
/// Parser ada di lapisan services; repository ini hanya menerima nilai
/// polos hasil parse.
class NotifRepository {
  NotifRepository(this._db,
      {TransactionRepository? transactions, this.maxRecords = 2000})
      : _tx = transactions ?? TransactionRepository(_db);

  final AppDatabase _db;
  final TransactionRepository _tx;

  /// Batas rekaman yang disimpan; yang terlama dibuang.
  final int maxRecords;

  /// Pemasukan minimal untuk saran kategori "Gaji".
  static const salaryMinAmount = 1000000;

  /// Tanggal minimal (hari di bulan) untuk saran kategori "Gaji".
  static const salaryMinDay = 25;

  // ─── Sumber (aplikasi terpilih) ────────────────────────────────────────

  /// Semua aplikasi terpilih, urut nama aplikasi.
  Stream<List<NotifSource>> watchSources() => (_db.select(_db.notifSources)
        ..orderBy([
          (s) => OrderingTerm.asc(s.appLabel.lower()),
          (s) => OrderingTerm.asc(s.packageName),
        ]))
      .watch();

  /// Tambah atau ganti aplikasi terpilih.
  Future<void> upsertSource({
    required String packageName,
    required String appLabel,
    int? walletId,
    bool enabled = true,
  }) async {
    final pkg = packageName.trim();
    if (pkg.isEmpty) {
      throw const InvalidInputException('Aplikasinya belum dipilih.');
    }
    if (walletId != null) await _checkWallet(walletId);
    final label = appLabel.trim();
    await _db.into(_db.notifSources).insertOnConflictUpdate(
        NotifSourcesCompanion.insert(
            packageName: pkg,
            appLabel: label.isEmpty ? pkg : label,
            walletId: Value(walletId),
            enabled: Value(enabled)));
  }

  /// Petakan aplikasi ke dompet (null = belum dipetakan).
  Future<void> setSourceWallet(String packageName, int? walletId) async {
    if (walletId != null) await _checkWallet(walletId);
    await (_db.update(_db.notifSources)
          ..where((s) => s.packageName.equals(packageName)))
        .write(NotifSourcesCompanion(walletId: Value(walletId)));
  }

  Future<void> setSourceEnabled(String packageName, bool enabled) =>
      (_db.update(_db.notifSources)
            ..where((s) => s.packageName.equals(packageName)))
          .write(NotifSourcesCompanion(enabled: Value(enabled)));

  /// Hapus aplikasi dari daftar (draft & rekaman lamanya tetap ada).
  Future<void> removeSource(String packageName) => (_db.delete(_db.notifSources)
        ..where((s) => s.packageName.equals(packageName)))
      .go();

  /// Nama paket aplikasi yang aktif dibaca (untuk listener native).
  Future<List<String>> enabledPackages() => (_db.selectOnly(_db.notifSources)
        ..addColumns([_db.notifSources.packageName])
        ..where(_db.notifSources.enabled.equals(true))
        ..orderBy([OrderingTerm.asc(_db.notifSources.packageName)]))
      .map((r) => r.read(_db.notifSources.packageName)!)
      .get();

  Future<void> _checkWallet(int walletId) async {
    final w = await (_db.select(_db.wallets)
          ..where((w) => w.id.equals(walletId)))
        .getSingleOrNull();
    if (w == null) {
      throw const InvalidInputException(
          'Dompetnya nggak ketemu, pilih yang lain ya.');
    }
  }

  // ─── Draft ─────────────────────────────────────────────────────────────

  /// Jendela anti-dobel untuk notifikasi dengan `key` Android sama (update
  /// / post ulang notifikasi yang sama, postTime bisa berubah). Pendek
  /// karena banyak app memakai id notifikasi tetap untuk semua transaksi.
  static const dedupeKeyWindow = Duration(minutes: 15);

  /// Jendela anti-dobel untuk isi sama tanpa key sama (app bank memasang
  /// ulang notifikasi dengan id baru).
  static const dedupeBodyWindow = Duration(minutes: 10);

  /// Isi kolom unik `dedupeKey` (format v2): memuat key Android supaya bisa
  /// dibaca lagi oleh [dedupeNotifKeyOf]. Pencegah dobel sebenarnya ada di
  /// [addDraft] (aturan key/isi + jendela waktu).
  static String dedupeKeyOf({
    required String packageName,
    required DateTime postedAt,
    required int amount,
    required String body,
    String? key,
  }) {
    final k = key ?? '';
    return 'v2|${k.length}:$k|$packageName|${postedAt.millisecondsSinceEpoch}|$amount|$body';
  }

  /// Key Android dari [dedupeKeyOf]; null untuk format lama / tanpa key.
  static String? dedupeNotifKeyOf(String dedupeKey) {
    final m = RegExp(r'^v2\|(\d+):').firstMatch(dedupeKey);
    if (m == null) return null;
    final len = int.parse(m.group(1)!);
    if (len == 0 || m.end + len > dedupeKey.length) return null;
    return dedupeKey.substring(m.end, m.end + len);
  }

  /// Isi ternormalisasi untuk perbandingan: huruf kecil, spasi dirapikan.
  static String normalizeBody(String body) => body.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Apakah notifikasi ini sama dengan draft yang sudah ada (status apa pun,
  /// termasuk diabaikan)? Sama jika paket & nominal sama DAN
  /// - `key` Android sama, selisih waktu ≤ [dedupeKeyWindow], dan lawan
  ///   transaksi sama (tanpa beda huruf besar/kecil) atau salah satunya
  ///   null ("sedang diproses" → "berhasil ke X" tetap satu draft); atau
  /// - isi ternormalisasi sama dengan selisih waktu ≤ [dedupeBodyWindow]
  ///   (kompromi disengaja: 2× isi identik dalam 10 menit = satu draft).
  /// Key sama tapi lawan transaksi beda (app ber-id notifikasi tetap) atau
  /// key beda & waktu berjauhan tetap jadi dua draft.
  Future<bool> isDuplicateDraft({
    required String packageName,
    required DateTime postedAt,
    required int amount,
    required String body,
    String? key,
    String? counterparty,
  }) async {
    final widest = dedupeKeyWindow > dedupeBodyWindow ? dedupeKeyWindow : dedupeBodyWindow;
    // postedAt disimpan per detik → beri kelonggaran 1 detik.
    const slack = Duration(seconds: 1);
    final candidates = await (_db.select(_db.notifDrafts)
          ..where((d) =>
              d.packageName.equals(packageName) &
              d.amount.equals(amount) &
              d.postedAt.isBetweenValues(postedAt.subtract(widest + slack), postedAt.add(widest + slack))))
        .get();
    final norm = normalizeBody(body);
    String? cpOf(String? v) {
      final t = v?.trim().toLowerCase();
      return t == null || t.isEmpty ? null : t;
    }

    final cp = cpOf(counterparty);
    for (final c in candidates) {
      final dt = c.postedAt.difference(postedAt).abs();
      if (key != null &&
          key.isNotEmpty &&
          dt <= dedupeKeyWindow + slack &&
          dedupeNotifKeyOf(c.dedupeKey) == key) {
        final other = cpOf(c.counterparty);
        if (cp == null || other == null || cp == other) return true;
      }
      if (dt <= dedupeBodyWindow + slack && normalizeBody(c.body) == norm) return true;
    }
    return false;
  }

  /// Simpan hasil parse sebagai draft `pending`. Dompet dari pemetaan
  /// sumber, kategori dari [guessCategory]. [key] = `StatusBarNotification.key`
  /// (opsional) untuk anti-dobel (lihat [isDuplicateDraft]).
  ///
  /// [requireSource] false = sumber semu (clipboard / Share, PRD §7.2): tidak
  /// perlu terdaftar di `notif_sources` dan dompet dibiarkan kosong (dipilih
  /// user saat konfirmasi). Aturan anti-dobel tetap berlaku.
  ///
  /// Mengembalikan id draft, atau null jika duplikat atau sumbernya tidak
  /// terdaftar/nonaktif. Lempar [InvalidInputException] untuk transfer atau
  /// nominal ≤ 0 (parser seharusnya tidak mengirim ini).
  Future<int?> addDraft({
    required String packageName,
    required String title,
    required String body,
    required DateTime postedAt,
    required TxType type,
    required int amount,
    String? counterparty,
    String? key,
    bool requireSource = true,
  }) {
    if (type == TxType.transfer) {
      throw const InvalidInputException(
          'Draft notifikasi cuma untuk pemasukan atau pengeluaran.');
    }
    if (amount <= 0) {
      throw const InvalidInputException('Nominal notifikasinya nggak valid.');
    }
    final notifKey = key == null || key.isEmpty ? null : key;
    return _db.transaction(() async {
      final source = await (_db.select(_db.notifSources)
            ..where((s) => s.packageName.equals(packageName)))
          .getSingleOrNull();
      if (requireSource && (source == null || !source.enabled)) return null;

      if (await isDuplicateDraft(
          packageName: packageName,
          postedAt: postedAt,
          amount: amount,
          body: body,
          key: notifKey,
          counterparty: counterparty)) {
        return null;
      }
      final dedupe = dedupeKeyOf(
          packageName: packageName, postedAt: postedAt, amount: amount, body: body, key: notifKey);

      final cp = counterparty?.trim();
      final categoryId = await guessCategory(
          type: type, counterparty: cp, amount: amount, date: postedAt);
      return _db.into(_db.notifDrafts).insert(NotifDraftsCompanion.insert(
            packageName: packageName,
            title: title,
            body: body,
            postedAt: postedAt,
            type: type,
            amount: amount,
            counterparty: Value(cp == null || cp.isEmpty ? null : cp),
            walletId: Value(requireSource ? source?.walletId : null),
            categoryId: Value(categoryId),
            dedupeKey: dedupe,
          ));
    });
  }

  /// Tebak kategori (PRD §7.1):
  /// 1. kategori transaksi terakhir bertipe sama yang catatannya = lawan
  ///    transaksi (tanpa beda huruf besar/kecil & spasi tepi), atau draft
  ///    tersimpan terakhir dengan lawan transaksi sama — mana yang terbaru;
  /// 2. jika tidak ada dan pemasukan ≥ Rp 1.000.000 di tanggal ≥ 25 →
  ///    kategori pemasukan "Gaji" (jika ada);
  /// 3. selain itu null.
  Future<int?> guessCategory({
    required TxType type,
    String? counterparty,
    required int amount,
    required DateTime date,
  }) async {
    final cp = counterparty?.trim().toLowerCase() ?? '';
    if (cp.isNotEmpty) {
      final fromTx = await _db.customSelect(
        '''
        SELECT t.category_id AS cat, t.date AS d FROM transactions t
        JOIN categories c ON c.id = t.category_id AND c.type = t.type
        WHERE t.type = ? AND LOWER(TRIM(t.note)) = ?
        ORDER BY t.date DESC, t.id DESC LIMIT 1
        ''',
        variables: [Variable.withInt(type.index), Variable.withString(cp)],
        readsFrom: {_db.transactions, _db.categories},
      ).getSingleOrNull();
      final fromDraft = await _db.customSelect(
        '''
        SELECT n.category_id AS cat, n.posted_at AS d FROM notif_drafts n
        JOIN categories c ON c.id = n.category_id AND c.type = n.type
        WHERE n.status = ? AND n.type = ? AND LOWER(TRIM(n.counterparty)) = ?
        ORDER BY n.posted_at DESC, n.id DESC LIMIT 1
        ''',
        variables: [
          Variable.withInt(NotifDraftStatus.saved.index),
          Variable.withInt(type.index),
          Variable.withString(cp),
        ],
        readsFrom: {_db.notifDrafts, _db.categories},
      ).getSingleOrNull();
      if (fromTx != null || fromDraft != null) {
        if (fromTx == null) return fromDraft!.read<int>('cat');
        if (fromDraft == null) return fromTx.read<int>('cat');
        // Keduanya ada: ambil yang paling baru (epoch detik).
        return fromDraft.read<int>('d') > fromTx.read<int>('d')
            ? fromDraft.read<int>('cat')
            : fromTx.read<int>('cat');
      }
    }
    if (type == TxType.income &&
        amount >= salaryMinAmount &&
        date.toLocal().day >= salaryMinDay) {
      final gaji = await (_db.select(_db.categories)
            ..where((c) =>
                c.type.equalsValue(TxType.income) &
                c.name.trim().lower().equals('gaji'))
            ..orderBy([
              (c) => OrderingTerm.asc(c.sortOrder),
              (c) => OrderingTerm.asc(c.id),
            ])
            ..limit(1))
          .getSingleOrNull();
      return gaji?.id;
    }
    return null;
  }

  /// Draft yang menunggu konfirmasi, terbaru dulu.
  Stream<List<NotifDraftView>> watchPendingDrafts() {
    final d = _db.notifDrafts;
    final q = _db.select(d).join([
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(d.categoryId)),
      leftOuterJoin(_db.wallets, _db.wallets.id.equalsExp(d.walletId)),
    ])
      ..where(d.status.equalsValue(NotifDraftStatus.pending))
      ..orderBy([OrderingTerm.desc(d.postedAt), OrderingTerm.desc(d.id)]);
    return q.watch().map((rows) => rows
        .map((r) => NotifDraftView(r.readTable(d),
            r.readTableOrNull(_db.categories), r.readTableOrNull(_db.wallets)))
        .toList());
  }

  /// Jumlah draft yang menunggu konfirmasi.
  Stream<int> watchPendingCount() {
    final count = _db.notifDrafts.id.count();
    return (_db.selectOnly(_db.notifDrafts)
          ..addColumns([count])
          ..where(
              _db.notifDrafts.status.equalsValue(NotifDraftStatus.pending)))
        .map((r) => r.read(count) ?? 0)
        .watchSingle();
  }

  /// Simpan draft jadi transaksi `auto` (catatan = lawan transaksi, tanggal
  /// = waktu notifikasi), lewat validasi yang sama dengan Catat. Nilai
  /// opsional menimpa isi draft (hasil edit di kartu konfirmasi). Atomik:
  /// transaksi dibuat + draft jadi `saved` dengan `txId`. Mengembalikan id
  /// transaksi. Lempar [InvalidInputException] jika draft sudah diproses
  /// atau dompet/kategori/nominal tidak valid.
  Future<int> confirmDraft(
    int id, {
    int? amount,
    int? categoryId,
    int? walletId,
    TxType? type,
    DateTime? date,
  }) =>
      _db.transaction(() async {
        final draft = await _pendingDraft(id);
        final txType = type ?? draft.type;
        final wallet = walletId ?? draft.walletId;
        final category = categoryId ?? draft.categoryId;
        final nominal = amount ?? draft.amount;
        if (txType == TxType.transfer) {
          throw const InvalidInputException(
              'Draft notifikasi cuma bisa jadi pemasukan atau pengeluaran.');
        }
        if (wallet == null) {
          throw const InvalidInputException('Pilih dompetnya dulu ya.');
        }
        if (category == null) {
          throw const InvalidInputException('Pilih kategorinya dulu ya.');
        }
        final int txId;
        try {
          txId = await _tx.add(
            type: txType,
            amount: nominal,
            walletId: wallet,
            categoryId: category,
            note: draft.counterparty ?? '',
            date: date ?? draft.postedAt,
            source: TxSource.auto,
          );
        } on TxValidationException catch (e) {
          throw InvalidInputException(e.message);
        }
        await (_db.update(_db.notifDrafts)..where((d) => d.id.equals(id)))
            .write(NotifDraftsCompanion(
          status: const Value(NotifDraftStatus.saved),
          txId: Value(txId),
          type: Value(txType),
          amount: Value(nominal),
          walletId: Value(wallet),
          categoryId: Value(category),
        ));
        return txId;
      });

  /// Abaikan draft (tidak membuat transaksi). Draft tetap disimpan supaya
  /// notifikasi yang sama tidak muncul lagi.
  Future<void> dismissDraft(int id) => _db.transaction(() async {
        await _pendingDraft(id);
        await (_db.update(_db.notifDrafts)..where((d) => d.id.equals(id)))
            .write(const NotifDraftsCompanion(
                status: Value(NotifDraftStatus.dismissed)));
      });

  Future<NotifDraft> _pendingDraft(int id) async {
    final draft = await (_db.select(_db.notifDrafts)
          ..where((d) => d.id.equals(id)))
        .getSingleOrNull();
    if (draft == null || draft.status != NotifDraftStatus.pending) {
      throw const InvalidInputException('Draft ini sudah diproses.');
    }
    return draft;
  }

  // ─── Rekaman (mode "Rekam notifikasi") ─────────────────────────────────

  /// Simpan teks mentah satu notifikasi; hanya [maxRecords] terbaru yang
  /// disimpan. Pemanggil yang mengecek setting `notifRecordEnabled`.
  /// Idempoten: rekaman identik (paket, judul, isi, waktu) tidak disimpan
  /// dua kali — aman saat antrean diproses ulang. Mengembalikan id rekaman.
  Future<int> addRecord({
    required String packageName,
    required String title,
    required String body,
    required DateTime postedAt,
  }) =>
      _db.transaction(() async {
        final existing = await (_db.select(_db.notifRecords)
              ..where((r) =>
                  r.packageName.equals(packageName) &
                  r.title.equals(title) &
                  r.body.equals(body) &
                  r.postedAt.equals(postedAt))
              ..limit(1))
            .getSingleOrNull();
        if (existing != null) return existing.id;
        final id = await _db.into(_db.notifRecords).insert(
            NotifRecordsCompanion.insert(
                packageName: packageName,
                title: title,
                body: body,
                postedAt: postedAt));
        await _db.customStatement(
          'DELETE FROM notif_records WHERE id NOT IN (SELECT id FROM '
          'notif_records ORDER BY posted_at DESC, id DESC LIMIT ?)',
          [maxRecords],
        );
        return id;
      });

  Stream<int> watchRecordCount() {
    final count = _db.notifRecords.id.count();
    return (_db.selectOnly(_db.notifRecords)..addColumns([count]))
        .map((r) => r.read(count) ?? 0)
        .watchSingle();
  }

  Future<void> clearRecords() => _db.delete(_db.notifRecords).go();

  /// Teks untuk file .txt: satu blok per notifikasi (lama → baru) berisi
  /// waktu lokal, paket, judul, isi; antar blok dipisah baris kosong.
  /// String kosong jika belum ada rekaman.
  Future<String> exportRecordsText() async {
    final rows = await (_db.select(_db.notifRecords)
          ..orderBy([
            (r) => OrderingTerm.asc(r.postedAt),
            (r) => OrderingTerm.asc(r.id),
          ]))
        .get();
    return rows
        .map((r) => [
              _stamp(r.postedAt),
              'Paket: ${r.packageName}',
              'Judul: ${r.title}',
              'Isi: ${r.body}',
            ].join('\n'))
        .join('\n\n');
  }

  static String _stamp(DateTime t) {
    final l = t.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)} '
        '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
  }
}
