// NotifRepository (PRD §7.1): sumber, draft (dedupe, sumber nonaktif,
// tebak kategori), konfirmasi/abaikan, rekaman & export.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late NotifRepository repo;
  late TransactionRepository txs;
  late WalletRepository wallets;

  const bcaPkg = 'com.bca.mybca';
  const seaPkg = 'id.co.seabank';
  final posted = DateTime(2026, 12, 10, 9, 30);

  setUp(() async {
    db = newTestDb();
    txs = TransactionRepository(db);
    wallets = WalletRepository(db);
    repo = NotifRepository(db, transactions: txs);
    await repo.upsertSource(
        packageName: bcaPkg, appLabel: 'myBCA', walletId: bcaId);
  });
  tearDown(() => db.close());

  Future<int?> draft({
    String pkg = bcaPkg,
    String body = 'Pembayaran Rp25.000 ke WARUNG BU SRI',
    DateTime? at,
    TxType type = TxType.expense,
    int amount = 25000,
    String? cp = 'WARUNG BU SRI',
    String? key,
  }) =>
      repo.addDraft(
          packageName: pkg,
          title: 'Catatan Finansial',
          body: body,
          postedAt: at ?? posted,
          type: type,
          amount: amount,
          counterparty: cp,
          key: key);

  Future<NotifDraft> draftRow(int id) =>
      (db.select(db.notifDrafts)..where((d) => d.id.equals(id))).getSingle();

  group('sumber', () {
    test('upsert, petakan dompet, nonaktifkan, hapus', () async {
      await repo.upsertSource(packageName: seaPkg, appLabel: 'SeaBank');
      var list = await repo.watchSources().first;
      expect(list.map((s) => (s.packageName, s.walletId, s.enabled)), [
        (bcaPkg, bcaId, true),
        (seaPkg, null, true),
      ]);

      await repo.setSourceWallet(seaPkg, gopayId);
      await repo.setSourceEnabled(bcaPkg, false);
      expect(await repo.enabledPackages(), [seaPkg]);
      list = await repo.watchSources().first;
      expect(list.last.walletId, gopayId);

      // Upsert ulang menimpa (tidak dobel).
      await repo.upsertSource(
          packageName: bcaPkg, appLabel: 'BCA', walletId: cashId);
      list = await repo.watchSources().first;
      expect(list, hasLength(2));
      expect(list.first.appLabel, 'BCA');
      expect(list.first.enabled, isTrue);

      await repo.removeSource(seaPkg);
      expect(await repo.enabledPackages(), [bcaPkg]);
    });

    test('dompet tidak ada ditolak', () async {
      await expectLater(
          repo.upsertSource(packageName: 'x', appLabel: 'X', walletId: 99),
          throwsA(isA<InvalidInputException>()));
      await expectLater(repo.setSourceWallet(bcaPkg, 99),
          throwsA(isA<InvalidInputException>()));
      await expectLater(repo.upsertSource(packageName: ' ', appLabel: 'X'),
          throwsA(isA<InvalidInputException>()));
    });

    test('hapus dompet → pemetaan jadi null', () async {
      final w = await wallets.add(name: 'Jago', kind: WalletKind.bank);
      await repo.setSourceWallet(bcaPkg, w);
      await wallets.delete(w);
      expect((await repo.watchSources().first).single.walletId, isNull);
    });
  });

  group('draft', () {
    test('dibuat pending dengan dompet dari pemetaan sumber', () async {
      final id = await draft();
      expect(id, isNotNull);
      final d = await draftRow(id!);
      expect(d.status, NotifDraftStatus.pending);
      expect(d.walletId, bcaId);
      expect(d.amount, 25000);
      expect(d.counterparty, 'WARUNG BU SRI');
      expect(d.dedupeKey,
          'v2|0:|$bcaPkg|${posted.millisecondsSinceEpoch}|25000|Pembayaran Rp25.000 ke WARUNG BU SRI');
    });

    test('key Android terbaca lagi dari dedupeKey', () {
      final k = NotifRepository.dedupeKeyOf(
          packageName: bcaPkg, postedAt: posted, amount: 1, body: 'x', key: '0|a|1|tag|b|10');
      expect(NotifRepository.dedupeNotifKeyOf(k), '0|a|1|tag|b|10');
      expect(NotifRepository.dedupeNotifKeyOf(NotifRepository.dedupeKeyOf(
          packageName: bcaPkg, postedAt: posted, amount: 1, body: 'x')), isNull);
      expect(NotifRepository.dedupeNotifKeyOf('$bcaPkg|1|isi lama'), isNull);
    });

    test('notifikasi sama tidak dibuat draft dua kali', () async {
      expect(await draft(), isNotNull);
      expect(await draft(), isNull);
      // Isi sama (beda spasi/huruf) dalam 10 menit → tetap dianggap sama.
      expect(await draft(at: posted.add(const Duration(minutes: 9)), body: ' pembayaran  Rp25.000 ke warung bu sri'),
          isNull);
      // Isi sama tapi > 10 menit kemudian → transaksi baru.
      expect(await draft(at: posted.add(const Duration(minutes: 11))), isNotNull);
      expect(await draft(body: 'lain'), isNotNull);
      // Yang sudah diabaikan pun tidak muncul lagi.
      final id = await draft(body: 'abaikan');
      await repo.dismissDraft(id!);
      expect(await draft(body: 'abaikan'), isNull);
      expect(await db.select(db.notifDrafts).get(), hasLength(4));
    });

    test('Q3-1: update notifikasi (key sama, postTime & isi beda) → 1 draft', () async {
      const k = '0|com.bca.mybca|7|null|10123';
      // "Diproses" (lawan transaksi belum ada) → "berhasil ke X".
      expect(await draft(key: k, body: 'Pembayaran Rp25.000 sedang diproses', cp: null), isNotNull);
      expect(
          await draft(
              key: k,
              at: posted.add(const Duration(minutes: 3)),
              body: 'Pembayaran Rp25.000 ke WARUNG BU SRI berhasil'),
          isNull);
      // Post ulang persis (key & waktu sama).
      expect(await draft(key: k, body: 'Pembayaran Rp25.000 sedang diproses', cp: null), isNull);
      // Lawan transaksi sama beda huruf → tetap sama.
      expect(await draft(key: k, at: posted.add(const Duration(minutes: 10)), body: 'isi lain', cp: 'warung bu sri'),
          isNull);
      expect(await db.select(db.notifDrafts).get(), hasLength(1));
    });

    test('H-1: key sama, nominal sama, lawan transaksi beda, jarak 40 menit → 2 draft', () async {
      const k = '0|com.ewallet|1|null|10123'; // app ber-id notifikasi tetap
      expect(await draft(key: k, amount: 15000, body: 'Bayar Rp15.000 ke KOPI A', cp: 'KOPI A'), isNotNull);
      expect(
          await draft(
              key: k,
              amount: 15000,
              at: posted.add(const Duration(minutes: 40)),
              body: 'Bayar Rp15.000 ke PARKIR B',
              cp: 'PARKIR B'),
          isNotNull);
      // Lawan beda walau dalam jendela 15 menit → tetap transaksi lain.
      expect(
          await draft(
              key: k,
              amount: 15000,
              at: posted.add(const Duration(minutes: 45)),
              body: 'Bayar Rp15.000 ke PARKIR C',
              cp: 'PARKIR C'),
          isNotNull);
      // Key sama, lawan sama, tapi > 15 menit & isi beda → transaksi baru.
      expect(
          await draft(
              key: k,
              amount: 15000,
              at: posted.add(const Duration(minutes: 20)),
              body: 'Bayar Rp15.000 ke KOPI A lagi',
              cp: 'KOPI A'),
          isNotNull);
      expect(await db.select(db.notifDrafts).get(), hasLength(4));
    });

    test('Q3-1: post ulang dengan key baru & isi sama dalam 10 menit → 1 draft', () async {
      expect(await draft(key: 'k1'), isNotNull);
      expect(await draft(key: 'k2', at: posted.add(const Duration(minutes: 5))), isNull);
      expect(await db.select(db.notifDrafts).get(), hasLength(1));
    });

    test('Q3-1: dua transaksi asli nominal sama, key beda, waktu jauh → 2 draft', () async {
      expect(await draft(key: 'k1'), isNotNull);
      expect(await draft(key: 'k2', at: posted.add(const Duration(hours: 3))), isNotNull);
      // Key sama tapi nominal beda → transaksi lain.
      expect(await draft(key: 'k1', amount: 30000, body: 'Pembayaran Rp30.000 ke WARUNG BU SRI'), isNotNull);
      // Key sama tapi jauh di luar jendela (app pakai id notifikasi tetap).
      expect(await draft(key: 'k1', at: posted.add(const Duration(days: 1))), isNotNull);
      expect(await db.select(db.notifDrafts).get(), hasLength(4));
    });

    test('sumber tidak terdaftar / nonaktif → tidak ada draft', () async {
      expect(await draft(pkg: 'com.lain'), isNull);
      await repo.setSourceEnabled(bcaPkg, false);
      expect(await draft(), isNull);
      expect(await db.select(db.notifDrafts).get(), isEmpty);
    });

    test('transfer & nominal ≤ 0 ditolak', () async {
      expect(() => draft(type: TxType.transfer),
          throwsA(isA<InvalidInputException>()));
      expect(() => draft(amount: 0), throwsA(isA<InvalidInputException>()));
    });

    test('lawan transaksi kosong disimpan null', () async {
      final id = await draft(cp: '   ');
      expect((await draftRow(id!)).counterparty, isNull);
    });
  });

  group('tebak kategori', () {
    test('dari transaksi terakhir dengan catatan sama (tipe sama)', () async {
      await txs.add(
          type: TxType.expense,
          amount: 10000,
          walletId: cashId,
          categoryId: makanId,
          note: 'warung bu sri',
          date: DateTime(2026, 11, 1));
      await txs.add(
          type: TxType.expense,
          amount: 10000,
          walletId: cashId,
          categoryId: transportId,
          note: ' Warung Bu Sri ',
          date: DateTime(2026, 12, 1));
      // Pemasukan dengan catatan sama tidak dihitung untuk pengeluaran.
      await txs.add(
          type: TxType.income,
          amount: 10000,
          walletId: cashId,
          categoryId: gajiId,
          note: 'WARUNG BU SRI',
          date: DateTime(2026, 12, 5));

      final id = await draft();
      expect((await draftRow(id!)).categoryId, transportId);
    });

    test('dari draft tersimpan sebelumnya jika lebih baru', () async {
      await txs.add(
          type: TxType.expense,
          amount: 10000,
          walletId: cashId,
          categoryId: makanId,
          note: 'Toko A',
          date: DateTime(2026, 10, 1));
      final first = await draft(body: 'b1', cp: 'Toko A', at: DateTime(2026, 12, 1));
      await repo.confirmDraft(first!, categoryId: transportId);
      // Transaksinya dihapus, tapi draft tersimpan tetap jadi riwayat.
      await txs.delete((await draftRow(first)).txId!);

      expect(
          await repo.guessCategory(
              type: TxType.expense,
              counterparty: 'toko a',
              amount: 1,
              date: posted),
          transportId);
    });

    test('tanpa riwayat: pemasukan ≥ 1 jt di tanggal ≥ 25 → Gaji', () async {
      Future<int?> guess(int amount, DateTime date,
              {TxType type = TxType.income}) =>
          repo.guessCategory(
              type: type, counterparty: 'PT MAJU', amount: amount, date: date);

      expect(await guess(1000000, DateTime(2026, 11, 25)), gajiId);
      expect(await guess(5000000, DateTime(2026, 11, 30)), gajiId);
      expect(await guess(999999, DateTime(2026, 11, 28)), isNull);
      expect(await guess(5000000, DateTime(2026, 11, 24)), isNull);
      expect(await guess(5000000, DateTime(2026, 11, 26), type: TxType.expense),
          isNull);

      // Nama "gaji" tanpa beda huruf besar/kecil; tanpa kategori Gaji → null.
      await db.customStatement(
          "UPDATE categories SET name = 'GAJI' WHERE id = $gajiId");
      expect(await guess(2000000, DateTime(2026, 11, 27)), gajiId);
      await db.customStatement(
          "UPDATE categories SET name = 'Upah' WHERE id = $gajiId");
      expect(await guess(2000000, DateTime(2026, 11, 27)), isNull);
    });

    test('riwayat mengalahkan saran Gaji', () async {
      await txs.add(
          type: TxType.income,
          amount: 3000000,
          walletId: bcaId,
          categoryId: 8,
          note: 'PT MAJU',
          date: DateTime(2026, 10, 1));
      expect(
          await repo.guessCategory(
              type: TxType.income,
              counterparty: 'PT MAJU',
              amount: 3000000,
              date: DateTime(2026, 11, 25)),
          8);
    });
  });

  group('konfirmasi & abaikan', () {
    test('konfirmasi membuat transaksi auto & saldo berubah', () async {
      await txs.add(
          type: TxType.expense,
          amount: 1000,
          walletId: cashId,
          categoryId: makanId,
          note: 'WARUNG BU SRI',
          date: DateTime(2026, 12, 1));
      final id = await draft();
      expect(await repo.watchPendingCount().first, 1);
      final pending = await repo.watchPendingDrafts().first;
      expect(pending.single.category?.id, makanId);
      expect(pending.single.wallet?.id, bcaId);

      final before = (await wallets.watchWallet(bcaId).first)!.balance;
      final txId = await repo.confirmDraft(id!);
      final tx = (await txs.getById(txId))!;
      expect(tx.source, TxSource.auto);
      expect(tx.type, TxType.expense);
      expect(tx.amount, 25000);
      expect(tx.walletId, bcaId);
      expect(tx.categoryId, makanId);
      expect(tx.note, 'WARUNG BU SRI');
      expect(tx.date, posted);
      expect((await wallets.watchWallet(bcaId).first)!.balance, before - 25000);

      final d = await draftRow(id);
      expect(d.status, NotifDraftStatus.saved);
      expect(d.txId, txId);
      expect(await repo.watchPendingCount().first, 0);
      expect(await repo.watchPendingDrafts().first, isEmpty);

      // Tidak bisa dikonfirmasi dua kali.
      await expectLater(
          repo.confirmDraft(id), throwsA(isA<InvalidInputException>()));
    });

    test('nilai hasil edit menimpa isi draft', () async {
      final id = await draft();
      final txId = await repo.confirmDraft(id!,
          amount: 30000,
          categoryId: gajiId,
          walletId: cashId,
          type: TxType.income,
          date: DateTime(2026, 12, 9));
      final tx = (await txs.getById(txId))!;
      expect((tx.type, tx.amount, tx.walletId, tx.categoryId, tx.date), (
        TxType.income,
        30000,
        cashId,
        gajiId,
        DateTime(2026, 12, 9),
      ));
      final d = await draftRow(id);
      expect((d.type, d.amount, d.walletId, d.categoryId),
          (TxType.income, 30000, cashId, gajiId));
    });

    test('tanpa dompet/kategori atau data tidak valid → ditolak, atomik',
        () async {
      await repo.upsertSource(packageName: seaPkg, appLabel: 'SeaBank');
      final noWallet = await draft(pkg: seaPkg, cp: null);
      await expectLater(repo.confirmDraft(noWallet!, categoryId: makanId),
          throwsA(isA<InvalidInputException>()));

      final noCat = await draft(cp: null, body: 'x');
      await expectLater(
          repo.confirmDraft(noCat!), throwsA(isA<InvalidInputException>()));
      // Kategori pemasukan untuk pengeluaran → ditolak validasi Catat.
      await expectLater(repo.confirmDraft(noCat, categoryId: gajiId),
          throwsA(isA<InvalidInputException>()));
      await expectLater(
          repo.confirmDraft(noCat, categoryId: makanId, amount: 0),
          throwsA(isA<InvalidInputException>()));
      await wallets.setArchived(bcaId, true);
      await expectLater(repo.confirmDraft(noCat, categoryId: makanId),
          throwsA(isA<InvalidInputException>()));

      expect(await db.select(db.transactions).get(), isEmpty);
      expect((await draftRow(noCat)).status, NotifDraftStatus.pending);
    });

    test('abaikan tidak membuat transaksi', () async {
      final id = await draft();
      await repo.dismissDraft(id!);
      expect((await draftRow(id)).status, NotifDraftStatus.dismissed);
      expect(await db.select(db.transactions).get(), isEmpty);
      expect(await repo.watchPendingCount().first, 0);
      await expectLater(
          repo.dismissDraft(id), throwsA(isA<InvalidInputException>()));
    });

    test('daftar pending urut waktu notifikasi terbaru dulu', () async {
      final a = await draft(body: 'a', at: DateTime(2026, 12, 1));
      final b = await draft(body: 'b', at: DateTime(2026, 12, 3));
      final c = await draft(body: 'c', at: DateTime(2026, 12, 2));
      expect((await repo.watchPendingDrafts().first).map((v) => v.id),
          [b, c, a]);
    });
  });

  group('rekaman', () {
    test('tambah, hitung, export teks, hapus', () async {
      await repo.addRecord(
          packageName: seaPkg,
          title: 'Transfer Masuk',
          body: 'Kamu baru menerima Rp150.000',
          postedAt: DateTime(2026, 12, 2, 10, 9, 5));
      await repo.addRecord(
          packageName: bcaPkg,
          title: 'Catatan Finansial',
          body: 'Pemasukan IDR 100,000.00',
          postedAt: DateTime(2026, 12, 1, 8, 0));
      expect(await repo.watchRecordCount().first, 2);

      expect(
          await repo.exportRecordsText(),
          '2026-12-01 08:00:00\n'
          'Paket: $bcaPkg\n'
          'Judul: Catatan Finansial\n'
          'Isi: Pemasukan IDR 100,000.00\n'
          '\n'
          '2026-12-02 10:09:05\n'
          'Paket: $seaPkg\n'
          'Judul: Transfer Masuk\n'
          'Isi: Kamu baru menerima Rp150.000');

      await repo.clearRecords();
      expect(await repo.watchRecordCount().first, 0);
      expect(await repo.exportRecordsText(), '');
    });

    test('hanya simpan N rekaman terbaru', () async {
      final small = NotifRepository(db, maxRecords: 3);
      for (var i = 1; i <= 5; i++) {
        await small.addRecord(
            packageName: bcaPkg,
            title: 't$i',
            body: 'b$i',
            postedAt: DateTime(2026, 12, i));
      }
      final rows = await db.select(db.notifRecords).get();
      expect(rows.map((r) => r.title), unorderedEquals(['t3', 't4', 't5']));
    });

    test('rekaman identik tidak disimpan dua kali (antrean diproses ulang)', () async {
      Future<int> add() => repo.addRecord(
          packageName: bcaPkg, title: 'T', body: 'B', postedAt: DateTime(2026, 12, 1, 8));
      final a = await add();
      expect(await add(), a);
      expect(await repo.watchRecordCount().first, 1);
    });
  });

  test('provider notif ikut berubah', () async {
    final container =
        ProviderContainer(overrides: [dbProvider.overrideWithValue(db)]);
    addTearDown(container.dispose);
    final subs = [
      container.listen(pendingNotifDraftCountProvider, (_, __) {}),
      container.listen(pendingNotifDraftsProvider, (_, __) {}),
      container.listen(notifSourcesProvider, (_, __) {}),
      container.listen(notifRecordCountProvider, (_, __) {}),
    ];
    expect(await container.read(pendingNotifDraftCountProvider.future), 0);
    expect((await container.read(notifSourcesProvider.future)).single.appLabel,
        'myBCA');

    await container.read(notifRepositoryProvider).addDraft(
        packageName: bcaPkg,
        title: 't',
        body: 'b',
        postedAt: posted,
        type: TxType.income,
        amount: 5000);
    await container.read(notifRepositoryProvider).addRecord(
        packageName: bcaPkg, title: 't', body: 'b', postedAt: posted);
    await Future<void>.delayed(Duration.zero);
    expect(await container.read(pendingNotifDraftCountProvider.future), 1);
    expect(await container.read(pendingNotifDraftsProvider.future), hasLength(1));
    expect(await container.read(notifRecordCountProvider.future), 1);
    for (final s in subs) {
      s.close();
    }
  });

  test('SettingKeys.notifRecordEnabled tersedia', () {
    expect(SettingKeys.notifRecordEnabled, 'notifRecordEnabled');
    expect(SettingKeys.autoCaptureEnabled, 'autoCaptureEnabled');
  });
}
