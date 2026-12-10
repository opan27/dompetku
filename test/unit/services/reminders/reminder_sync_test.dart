// Sinkron pengingat (T-31): pemetaan DueSource → DueItem, debounce/dedupe,
// dan perilaku sakelar billReminderEnabled lewat provider penggerak.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/models.dart' as data;
import 'package:dompetku/data/providers.dart' hide DueKind;
import 'package:dompetku/services/reminders/reminder_service.dart';
import 'package:dompetku/services/reminders/reminder_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../repositories/test_db.dart';

class FakeReminderService implements ReminderService {
  final calls = <List<DueItem>>[];
  bool permission = true;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> syncAll(List<DueItem> items) async => calls.add(items);

  @override
  Future<void> cancelAll() async => calls.add(const []);
}

data.DueSource src(String key, {data.DueKind kind = data.DueKind.bill, int amount = 100000}) =>
    data.DueSource(key: key, title: 'Item $key', amount: amount, dueDate: DateTime(2026, 12, 20), kind: kind);

/// Tunggu sampai [cond] benar (stream Drift & antrean butuh beberapa putaran).
Future<void> until(bool Function() cond) async {
  for (var i = 0; i < 200 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(cond(), isTrue, reason: 'kondisi tidak tercapai');
}

void main() {
  test('pemetaan DueSource → DueItem (semua jenis)', () {
    for (final (kind, expected) in const [
      (data.DueKind.bill, DueKind.bill),
      (data.DueKind.debt, DueKind.debt),
      (data.DueKind.paylater, DueKind.paylater),
    ]) {
      final item = dueItemFromSource(src('x:1', kind: kind, amount: 4500));
      expect(item.key, 'x:1');
      expect(item.title, 'Item x:1');
      expect(item.amount, 4500);
      expect(item.dueDate, DateTime(2026, 12, 20));
      expect(item.kind, expected);
    }
  });

  group('ReminderSync', () {
    test('daftar sama tidak dikirim ulang; mati → kosong sekali', () async {
      final fake = FakeReminderService();
      final sync = ReminderSync(fake, debounce: Duration.zero);
      sync.schedule([src('bill:1')]);
      sync.schedule([src('bill:1')]);
      await sync.idle();
      expect(fake.calls.length, 1);
      expect(fake.calls.single.single.key, 'bill:1');

      sync.schedule([src('bill:1'), src('debt:2', kind: data.DueKind.debt)]);
      await sync.idle();
      expect(fake.calls.length, 2);

      sync.disable();
      sync.disable();
      await sync.idle();
      expect(fake.calls.length, 3);
      expect(fake.calls.last, isEmpty);

      // Nyala lagi → daftar yang sama dikirim ulang.
      sync.schedule([src('bill:1')]);
      await sync.idle();
      expect(fake.calls.length, 4);
    });

    test('debounce: perubahan beruntun cuma sekali sinkron', () async {
      final fake = FakeReminderService();
      final sync = ReminderSync(fake, debounce: const Duration(milliseconds: 30));
      addTearDown(sync.dispose);
      for (var i = 1; i <= 5; i++) {
        sync.schedule([src('bill:$i')]);
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await sync.idle();
      expect(fake.calls.length, 1);
      expect(fake.calls.single.single.key, 'bill:5');
    });
  });

  group('reminderSyncRunnerProvider', () {
    late AppDatabase db;
    late ProviderContainer c;
    late FakeReminderService fake;

    setUp(() {
      db = newTestDb();
      fake = FakeReminderService();
      c = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 8, 10)),
        reminderServiceProvider.overrideWithValue(fake),
        reminderSyncProvider.overrideWith((ref) => ReminderSync(fake, debounce: Duration.zero)),
      ]);
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    test('mati (default) → kosong; nyala → tagihan, utang & paylater; berubah → sinkron ulang', () async {
      final bills = c.read(recurringBillRepositoryProvider);
      await bills.add(name: 'Kos', amount: 1500000, walletId: bcaId, dayOfMonth: 10);
      await c.read(debtRepositoryProvider).add(
          person: 'Andi', direction: DebtDirection.iOwe, amount: 50000, dueDate: DateTime(2026, 12, 15));
      final pl = await c.read(walletRepositoryProvider).add(name: 'SPayLater', kind: WalletKind.paylater, dueDay: 25);
      await c.read(transactionRepositoryProvider).add(
          type: TxType.expense, amount: 200000, walletId: pl, categoryId: makanId, date: DateTime(2026, 12, 1));

      c.listen(reminderSyncRunnerProvider, (_, __) {});
      await until(() => fake.calls.isNotEmpty);
      expect(fake.calls.single, isEmpty, reason: 'sakelar mati → batalkan semua');

      await c.read(settingsRepositoryProvider).setBool(SettingKeys.billReminderEnabled, true);
      await until(() => fake.calls.length == 2);
      final items = fake.calls.last;
      expect(items.map((i) => i.key), ['bill:1', 'debt:1', 'paylater:$pl']);
      expect(items.map((i) => i.kind), [DueKind.bill, DueKind.debt, DueKind.paylater]);
      expect(items.first.dueDate, DateTime(2026, 12, 10));
      expect(items.last.amount, 200000);

      await bills.setActive(1, false);
      await until(() => fake.calls.length == 3);
      expect(fake.calls.last.map((i) => i.key), ['debt:1', 'paylater:$pl']);

      await c.read(settingsRepositoryProvider).setBool(SettingKeys.billReminderEnabled, false);
      await until(() => fake.calls.length == 4);
      expect(fake.calls.last, isEmpty);

      // Selama mati, perubahan data tidak menjadwalkan apa pun.
      await bills.setActive(1, true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fake.calls.length, 4);
    });
  });
}
