import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/budget_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'budget_test_utils.dart';

void main() {
  testWidgets('kosong: ajakan ramah + tambah target (validasi tampil)', (tester) async {
    final c = await pumpBudget(tester);
    await openTab(tester, 'Target');
    expect(dompiMood(tester), DompiMood.happy);
    expect(find.text('Mau nabung buat apa? Bikin target pertamamu yuk!'), findsOneWidget);

    await tapVisible(tester, find.text('Bikin target pertama'));
    expect(find.text('Target baru'), findsOneWidget);
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.text('Nama target belum diisi.'), findsOneWidget);

    await tester.enterText(fieldOf('Nama target'), 'HP baru');
    await tester.enterText(fieldOf('Mau ngumpulin'), '5000000');
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text('HP baru'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Rp 0 / Rp 5.000.000'), findsOneWidget);
    expect(find.text('Tanpa tenggat'), findsOneWidget);
    // Stream drift `.first` tidak selesai di fake async: baca provider yang sedang ditonton layar.
    final goals = c.read(goalsOverviewProvider).value!.goals;
    expect(goals.single.target, 5000000);
  });

  testWidgets('kartu target: %, nominal, tenggat & sisa hari, balon target terdekat', (tester) async {
    await pumpBudget(tester, seed: (c) async {
      final id = await addGoal(c, 'HP baru', 5000000, deadline: DateTime(2027, 3, 1));
      await c.read(goalRepositoryProvider).addDeposit(id, 3200000);
    });
    await openTab(tester, 'Target');
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('Rp 3.200.000 / Rp 5.000.000'), findsOneWidget);
    expect(find.text('1 Mar 2027 · 83 hari lagi'), findsOneWidget);
    expect(find.text('HP baru tinggal 36% lagi. Gas terus!'), findsOneWidget);
    final bar = tester.widget<BrutalProgress>(find.byType(BrutalProgress));
    expect(bar.striped, isTrue);
  });

  testWidgets('tabung tanpa potong saldo: saldo dompet tetap', (tester) async {
    final c = await pumpBudget(tester, seed: (c) async {
      await seedIncome(c);
      await addGoal(c, 'HP baru', 5000000);
    });
    await openTab(tester, 'Target');
    await tapVisible(tester, buttonLabeled('Tabung ke HP baru'));
    expect(find.text('Tabung buat HP baru'), findsOneWidget);
    await tester.enterText(fieldOf('Nominal'), '1000000');
    await tester.tap(inSheet(find.text('Tabung')));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text('20%'), findsOneWidget);
    expect(find.text('Rp 1.000.000 / Rp 5.000.000'), findsOneWidget);
    expect(await balanceOf(c, bcaId), 2800000);
    final wallets = await c.read(walletRepositoryProvider).watchWallets(includeArchived: true).first;
    expect(wallets.where((w) => w.name == 'Celengan'), isEmpty, reason: 'tanpa potong saldo, Celengan tidak dibuat');
  });

  testWidgets('tabung potong saldo: pilih dompet, saldo pindah ke Celengan', (tester) async {
    final c = await pumpBudget(tester, seed: (c) async {
      await seedIncome(c);
      await addGoal(c, 'HP baru', 5000000);
    });
    await openTab(tester, 'Target');
    await tapVisible(tester, buttonLabeled('Tabung ke HP baru'));
    await tester.enterText(fieldOf('Nominal'), '1000000');
    await tester.tap(find.bySemanticsLabel('Potong saldo dompet').last);
    await tester.pumpAndSettle();
    expect(find.text('Dari dompet'), findsOneWidget);
    await tester.tap(inSheet(find.text('BCA')));
    await tester.pumpAndSettle();
    expect(find.text('Saldo BCA: Rp 2.800.000'), findsOneWidget);
    await tester.tap(inSheet(find.text('Tabung')));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text('Rp 1.000.000 ditabung dari BCA ke Celengan buat HP baru!'), findsOneWidget);
    expect(await balanceOf(c, bcaId), 1800000);
    final celengan =
        (await c.read(walletRepositoryProvider).watchWallets().first).firstWhere((w) => w.name == 'Celengan');
    expect(celengan.balance, 1000000);
    expect(find.text('20%'), findsOneWidget);
  });

  testWidgets('nominal tabung kosong: error tampil, sheet tetap terbuka', (tester) async {
    await pumpBudget(tester, seed: (c) => addGoal(c, 'HP baru', 5000000));
    await openTab(tester, 'Target');
    await tapVisible(tester, buttonLabeled('Tabung ke HP baru'));
    await tester.tap(inSheet(find.text('Tabung')));
    await tester.pumpAndSettle();
    expect(find.text('Nominal setorannya masih nol, isi dulu ya.'), findsOneWidget);
    expect(find.byType(BrutalSheet), findsOneWidget);
  });

  testWidgets('target 100%: Dompi merayakan', (tester) async {
    await pumpBudget(tester, seed: (c) async {
      final id = await addGoal(c, 'Sepatu', 750000);
      await c.read(goalRepositoryProvider).addDeposit(id, 800000);
      await addGoal(c, 'Liburan Bali', 5000000);
    });
    await openTab(tester, 'Target');
    expect(dompiMood(tester), DompiMood.celebrate);
    expect(find.text('Yeay! Target Sepatu udah tercapai!'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Target tercapai!'), findsOneWidget);
  });

  testWidgets('ubah & hapus target dengan konfirmasi', (tester) async {
    final c = await pumpBudget(tester, seed: (c) => addGoal(c, 'HP baru', 5000000));
    await openTab(tester, 'Target');
    await tapVisible(tester, buttonLabeled('Ubah target HP baru'));
    expect(find.text('Ubah target'), findsOneWidget);
    await tester.enterText(fieldOf('Nama target'), 'HP impian');
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.text('HP impian'), findsOneWidget);

    await tapVisible(tester, buttonLabeled('Ubah target HP impian'));
    await tester.ensureVisible(inSheet(find.text('Hapus target')));
    await tester.tap(inSheet(find.text('Hapus target')));
    await tester.pumpAndSettle();
    expect(find.text('Hapus HP impian?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsOneWidget, reason: 'batal = tidak terhapus');

    await tester.tap(inSheet(find.text('Hapus target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text('HP impian'), findsNothing);
    expect(c.read(goalsOverviewProvider).value!.goals, isEmpty);
  });

  testWidgets('tanpa tombol bersarang & target sentuh ≥ 44', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBudget(tester, seed: (c) => addGoal(c, 'HP baru', 5000000));
    await openTab(tester, 'Target');
    expectNoNestedButtons(tester);
    expectMinTouch(tester, buttonLabeled('Tabung ke HP baru'));
    expectMinTouch(tester, find.byTooltip('Tambah target'));
    await tapVisible(tester, buttonLabeled('Tabung ke HP baru'));
    await tester.tap(find.bySemanticsLabel('Potong saldo dompet').last);
    await tester.pumpAndSettle();
    expectNoNestedButtons(tester);
    semantics.dispose();
  });
}
