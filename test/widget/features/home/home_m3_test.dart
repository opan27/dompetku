// Beranda M3: baris paylater di kartu saldo (T-38), kartu konfirmasi catat
// otomatis + badge lonceng (T-34), tombol cepat Scan struk (T-32).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/home/home_controller.dart';
import 'package:dompetku/features/home/home_screen.dart';
import 'package:dompetku/features/home/widgets/notif_draft_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

const _bca = 2, _gopay = 3, _makan = 1, _gaji = 7;
const _seabank = 'id.co.bankbkemobile.digitalbank';

/// Draft "Pemasukan Rp 150.000 dari GOOGLE IRELAND LTD" (+ [extra] draft lain).
Future<void> seedDrafts(ProviderContainer c, {int extra = 0, int? walletId = _bca}) async {
  final notif = c.read(notifRepositoryProvider);
  await notif.upsertSource(packageName: _seabank, appLabel: 'SeaBank', walletId: walletId);
  await notif.addDraft(
    packageName: _seabank,
    title: 'Transfer Masuk',
    body: 'Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD',
    postedAt: DateTime(2026, 12, 8, 9),
    type: TxType.income,
    amount: 150000,
    counterparty: 'GOOGLE IRELAND LTD',
  );
  for (var i = 0; i < extra; i++) {
    await notif.addDraft(
      packageName: _seabank,
      title: 'Pembayaran',
      body: 'Pembayaran $i',
      postedAt: DateTime(2026, 12, 7, 8, i),
      type: TxType.expense,
      amount: 10000 + i,
      counterparty: 'WARUNG $i',
    );
  }
}

/// Paylater berutang 300.000 (limit 1.500.000, jatuh tempo tgl 10) + saldo BCA 1.000.000.
Future<int> seedPaylater(ProviderContainer c) async {
  final id = await c.read(walletRepositoryProvider).add(
      name: 'SPayLater', kind: WalletKind.paylater, creditLimit: 1500000, dueDay: 10, initialBalance: -100000);
  final tx = c.read(transactionRepositoryProvider);
  await tx.add(type: TxType.income, amount: 1000000, walletId: _bca, categoryId: _gaji, date: DateTime(2026, 12, 1));
  await tx.add(type: TxType.expense, amount: 200000, walletId: id, categoryId: _makan, date: DateTime(2026, 12, 2));
  return id;
}

Future<ProviderContainer> _pump(WidgetTester tester, Future<void> Function(ProviderContainer c) seed) async {
  final c = await pumpApp(tester, const HomeScreen());
  await seed(c);
  await tester.pumpAndSettle();
  return c;
}

/// Gulir sampai [f] terlihat lalu ketuk (isi sheet bisa lebih tinggi dari layar).
Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

final _sheetSave = find.descendant(of: find.byType(BrutalSheet), matching: find.widgetWithText(BrutalButton, 'Simpan'));

Future<List<Transaction>> _allTx(ProviderContainer c) {
  final db = c.read(dbProvider);
  return db.select(db.transactions).get();
}

void main() {
  group('paylater di kartu saldo', () {
    testWidgets('saldo = non-paylater; utang, uang bebas, sisa limit; Dompi tidak panik', (tester) async {
      await _pump(tester, (c) => seedPaylater(c));
      expect(find.text('Rp 1.000.000'), findsOneWidget, reason: 'total saldo tanpa paylater');
      expect(find.byKey(const Key('home-paylater')), findsOneWidget);
      expect(find.text('Utang paylater'), findsOneWidget);
      expect(find.text('Rp 300.000'), findsOneWidget);
      expect(find.text('Uang bebas'), findsOneWidget);
      expect(find.text('Rp 700.000'), findsOneWidget);
      expect(find.text('Sisa limit'), findsOneWidget);
      expect(find.text('Rp 1.200.000'), findsOneWidget);
      final mascot = tester.widget<DompiMascot>(find.byType(DompiMascot).first);
      expect(mascot.mood, DompiMood.happy, reason: 'paylater minus bukan saldo minus');
    });

    testWidgets('tanpa utang paylater: baris paylater tidak tampil', (tester) async {
      await _pump(tester, (c) async {
        await c.read(walletRepositoryProvider).add(name: 'Kredivo', kind: WalletKind.paylater);
      });
      expect(find.byKey(const Key('home-paylater')), findsNothing);
    });

    testWidgets('ikut disamarkan tombol mata', (tester) async {
      await _pump(tester, (c) async {
        await seedPaylater(c);
        await c.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, true);
      });
      expect(find.text('Utang paylater'), findsOneWidget);
      expect(find.text('Rp 300.000'), findsNothing);
      expect(find.text('Rp 700.000'), findsNothing);
    });

    testWidgets('dompet biasa minus tetap bikin Dompi panik', (tester) async {
      await _pump(tester, (c) => c.read(transactionRepositoryProvider)
          .add(type: TxType.expense, amount: 5000, walletId: _gopay, categoryId: _makan, date: testNow));
      expect(tester.widget<DompiMascot>(find.byType(DompiMascot).first).mood, DompiMood.panic);
    });
  });

  group('kartu konfirmasi catat otomatis', () {
    testWidgets('tampil dengan tebakan kategori, Simpan 1 ketukan → transaksi AUTO', (tester) async {
      final c = await _pump(tester, (c) => seedDrafts(c));
      expect(find.text('Pemasukan Rp 150.000 dari GOOGLE IRELAND LTD'), findsOneWidget);
      expect(find.text('Gaji?'), findsNothing, reason: 'tanggal 8 < 25 → tanpa tebakan');
      expect(find.text('Pilih kategori'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Notifikasi, 1 baru')), findsOneWidget);
      expect(find.text('1'), findsOneWidget, reason: 'badge lonceng');

      // Belum ada kategori → Simpan membuka Ubah.
      await tester.tap(find.widgetWithText(BrutalButton, 'Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Ubah sebelum simpan'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('draft-cat-$_gaji')));
      await _tap(tester, _sheetSave);

      final tx = (await _allTx(c)).single;
      expect(tx.source, TxSource.auto);
      expect(tx.amount, 150000);
      expect(tx.categoryId, _gaji);
      expect(tx.walletId, _bca);
      expect(tx.note, 'GOOGLE IRELAND LTD');
      expect(find.byType(NotifDraftCard), findsNothing);
      expect(find.text(NotifDraftCard.savedMessage), findsOneWidget);
      expect(find.text('AUTO'), findsOneWidget, reason: 'label AUTO di transaksi terakhir');
    });

    testWidgets('kategori tertebak → Simpan langsung tersimpan', (tester) async {
      final c = await _pump(tester, (c) async {
        await c.read(transactionRepositoryProvider).add(
            type: TxType.income, amount: 99000, walletId: _bca, categoryId: _gaji, note: 'GOOGLE IRELAND LTD', date: DateTime(2026, 11, 1));
        await seedDrafts(c);
      });
      expect(find.text('Gaji?'), findsOneWidget);
      await tester.tap(find.widgetWithText(BrutalButton, 'Simpan'));
      await tester.pumpAndSettle();
      final list = await _allTx(c);
      expect(list.where((t) => t.source == TxSource.auto), hasLength(1));
      expect(find.text(NotifDraftCard.savedMessage), findsOneWidget);
    });

    testWidgets('Ubah: ganti jenis, nominal, dompet', (tester) async {
      final c = await _pump(tester, (c) => seedDrafts(c));
      await tester.tap(find.widgetWithText(BrutalButton, 'Ubah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '125000');
      await _tap(tester, find.byKey(const ValueKey('draft-cat-$_makan')));
      await _tap(tester, find.byKey(const ValueKey('draft-wallet-$_gopay')));
      await _tap(tester, _sheetSave);
      final tx = (await _allTx(c)).single;
      expect(tx.type, TxType.expense);
      expect(tx.amount, 125000);
      expect(tx.walletId, _gopay);
      expect(tx.categoryId, _makan);
    });

    testWidgets('Abaikan: kartu hilang tanpa transaksi', (tester) async {
      final c = await _pump(tester, (c) => seedDrafts(c));
      await tester.tap(find.widgetWithText(BrutalButton, 'Abaikan'));
      await tester.pumpAndSettle();
      expect(find.byType(NotifDraftCard), findsNothing);
      expect(await _allTx(c), isEmpty);
      expect(find.text(NotifDraftCard.dismissedMessage), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Notifikasi\$')), findsOneWidget);
    });

    testWidgets('lebih dari 1 draft: satu kartu + "+2 lagi" membuka sheet', (tester) async {
      await _pump(tester, (c) => seedDrafts(c, extra: 2));
      expect(find.byType(NotifDraftCard), findsOneWidget);
      await tester.tap(find.text('+2 lagi'));
      await tester.pumpAndSettle();
      expect(find.text('NUNGGU KONFIRMASI (3)'), findsOneWidget);
      expect(find.descendant(of: find.byType(BrutalSheet), matching: find.byType(NotifDraftCard)), findsNWidgets(3));
    });

    testWidgets('nominal draft disamarkan kalau saldo disembunyikan', (tester) async {
      await _pump(tester, (c) async {
        await seedDrafts(c);
        await c.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, true);
      });
      expect(find.text('Pemasukan $hiddenRupiah dari GOOGLE IRELAND LTD'), findsOneWidget);
    });
  });

  group('lonceng notifikasi', () {
    testWidgets('badge = draft + jatuh tempo ≤ 3 hari; sheet berisi keduanya', (tester) async {
      await _pump(tester, (c) async {
        await seedDrafts(c);
        // Utang jatuh tempo besok (≤ 3 hari) + satu yang masih jauh.
        await c.read(debtRepositoryProvider).add(
            person: 'Rina', direction: DebtDirection.iOwe, amount: 50000, dueDate: DateTime(2026, 12, 9));
        await c.read(debtRepositoryProvider).add(
            person: 'Bagas', direction: DebtDirection.iOwe, amount: 50000, dueDate: DateTime(2027, 1, 20));
      });
      expect(find.bySemanticsLabel(RegExp('Notifikasi, 2 baru')), findsOneWidget);
      await tester.tap(find.byTooltip('Notifikasi, 2 baru'));
      await tester.pumpAndSettle();
      expect(find.text('JATUH TEMPO'), findsOneWidget);
      expect(find.textContaining('Besok'), findsOneWidget);
      expect(find.textContaining('Bagas'), findsNothing);
    });

    testWidgets('kosong: sheet dengan pesan santai', (tester) async {
      await _pump(tester, (_) async {});
      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada pengingat. Santai dulu!'), findsOneWidget);
    });
  });

  test('badge lebih dari 9 jadi 9+', () {
    expect(CountBadge.textOf(3), '3');
    expect(CountBadge.textOf(12), '9+');
  });

  testWidgets('scanner tidak didukung: tombol cepat Scan struk kasih snackbar', (tester) async {
    await _pump(tester, (_) async {});
    await tester.tap(find.text('Scan struk'));
    await tester.pump();
    expect(find.text('Scan struk cuma ada di aplikasi HP ya.'), findsOneWidget);
    expect(homeRecentLimit, 5);
  });
}
