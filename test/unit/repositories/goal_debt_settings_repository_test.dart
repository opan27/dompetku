import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = newTestDb());
  tearDown(() => db.close());

  group('GoalRepository', () {
    late GoalRepository goals;
    setUp(() => goals = GoalRepository(db));

    test('tambah, edit, hapus target', () async {
      final id = await goals.add(name: 'Laptop', target: 8000000);
      await goals.update(
          id: id, name: 'Laptop baru', target: 9000000, deadline: null);
      final g = (await goals.watchGoal(id).first)!;
      expect(g.goal.name, 'Laptop baru');
      expect(g.target, 9000000);
      expect(g.saved, 0);

      await goals.addDeposit(id, 100000);
      await goals.delete(id); // setoran ikut terhapus (cascade)
      expect(await goals.watchGoals().first, isEmpty);
      expect(await db.select(db.goalDeposits).get(), isEmpty);
    });

    test('setoran menambah saved; hapus setoran mengurangi', () async {
      final id = await goals.add(name: 'HP', target: 1000000);
      await goals.addDeposit(id, 300000, date: DateTime(2026, 3, 1));
      final d2 = await goals.addDeposit(id, 200000, date: DateTime(2026, 3, 5));

      var g = (await goals.watchGoal(id).first)!;
      expect(g.saved, 500000);
      expect(g.percent, 50);
      expect(g.remaining, 500000);
      expect(g.isCompleted, isFalse);

      final deposits = await goals.watchDeposits(id).first;
      expect(deposits.map((d) => d.amount), [200000, 300000]);

      await goals.deleteDeposit(d2);
      g = (await goals.watchGoal(id).first)!;
      expect(g.saved, 300000);

      await goals.addDeposit(id, 800000);
      g = (await goals.watchGoal(id).first)!;
      expect(g.isCompleted, isTrue);
      expect(g.percent, 100);
      expect(g.remaining, 0);
    });

    test('nominal setoran dan target harus > 0', () async {
      final id = await goals.add(name: 'A', target: 1);
      expect(
          () => goals.addDeposit(id, 0), throwsA(isA<InvalidInputException>()));
      expect(() => goals.add(name: 'B', target: 0),
          throwsA(isA<InvalidInputException>()));
    });
  });

  group('DebtRepository', () {
    late DebtRepository debts;
    setUp(() => debts = DebtRepository(db));

    test('cicilan mengurangi sisa, tandai lunas, hapus cicilan', () async {
      final id = await debts.add(
          person: 'Budi',
          direction: DebtDirection.theyOweMe,
          amount: 500000,
          dueDate: DateTime(2026, 3, 12));
      final p1 = await debts.addPayment(id, 200000);
      var d = (await debts.watchDebt(id).first)!;
      expect(d.remaining, 300000);
      expect(d.isPaid, isFalse);
      expect(d.daysUntilDue(DateTime(2026, 3, 10, 22)), 2);
      expect(d.isDueSoon(DateTime(2026, 3, 10)), isTrue);
      expect(d.isDueSoon(DateTime(2026, 3, 1)), isFalse);

      expect(() => debts.addPayment(id, 300001),
          throwsA(isA<InvalidInputException>()));

      await debts.markPaid(id);
      d = (await debts.watchDebt(id).first)!;
      expect(d.isPaid, isTrue);
      expect(d.remaining, 0);
      expect(await debts.markPaid(id), isNull);
      expect(await debts.watchPayments(id).first, hasLength(2));

      await debts.deletePayment(p1);
      d = (await debts.watchDebt(id).first)!;
      expect(d.remaining, 200000);
    });

    test('ringkasan piutang vs utang, filter arah, hapus cascade', () async {
      final a = await debts.add(
          person: 'Ani', direction: DebtDirection.theyOweMe, amount: 100000);
      await debts.add(
          person: 'Kos', direction: DebtDirection.iOwe, amount: 700000);
      await debts.addPayment(a, 40000);

      expect(await debts.watchSummary().first,
          const DebtSummary(theyOweMe: 60000, iOwe: 700000));
      final iOwe = await debts.watchDebts(direction: DebtDirection.iOwe).first;
      expect(iOwe.single.debt.person, 'Kos');

      await debts.update(
          id: a,
          person: 'Ani S',
          direction: DebtDirection.theyOweMe,
          amount: 150000);
      expect((await debts.watchDebt(a).first)!.remaining, 110000);

      await debts.delete(a);
      expect(await db.select(db.debtPayments).get(), isEmpty);
    });

    test('ubah nominal tidak boleh di bawah yang sudah dibayar', () async {
      final a = await debts.add(
          person: 'Andi', direction: DebtDirection.theyOweMe, amount: 200000);
      await debts.addPayment(a, 50000);
      await expectLater(
          debts.update(
              id: a, person: 'Andi', direction: DebtDirection.theyOweMe, amount: 30000),
          throwsA(isA<InvalidInputException>().having(
              (e) => e.message, 'message', contains('Rp 50.000'))));
      expect((await debts.watchDebt(a).first)!.debt.amount, 200000);
      // Pas sama dengan yang dibayar boleh (jadi lunas).
      await debts.update(
          id: a, person: 'Andi', direction: DebtDirection.theyOweMe, amount: 50000);
      expect((await debts.watchDebt(a).first)!.isPaid, isTrue);
    });
  });

  group('SettingsRepository', () {
    late SettingsRepository settings;
    setUp(() => settings = SettingsRepository(db));

    test('get/set bertipe string, bool, int + remove', () async {
      expect(await settings.getBool(SettingKeys.bioEnabled), isNull);
      await settings.setBool(SettingKeys.bioEnabled, true);
      expect(await settings.getBool(SettingKeys.bioEnabled), isTrue);
      await settings.setBool(SettingKeys.bioEnabled, false);
      expect(await settings.getBool(SettingKeys.bioEnabled), isFalse);

      await settings.setInt(SettingKeys.streak, 7);
      expect(await settings.getInt(SettingKeys.streak), 7);

      await settings.setString(SettingKeys.nickname, 'Taf');
      expect(await settings.getString(SettingKeys.nickname), 'Taf');
      expect(await settings.getInt(SettingKeys.nickname), isNull);

      await settings.remove(SettingKeys.nickname);
      expect(await settings.getString(SettingKeys.nickname), isNull);
    });

    test('stream mengikuti perubahan', () async {
      final values = <bool?>[];
      final sub =
          settings.watchBool(SettingKeys.hideBalance).listen(values.add);
      await pumpEventQueue();
      await settings.setBool(SettingKeys.hideBalance, true);
      await pumpEventQueue();
      await settings.setBool(SettingKeys.hideBalance, false);
      await pumpEventQueue();
      await sub.cancel();
      expect(values, [null, true, false]);
    });
  });
}
