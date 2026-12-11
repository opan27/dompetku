import 'package:dompetku/services/reminders/reminder_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

DueItem item(DateTime due, {String key = 'bill:1', DueKind kind = DueKind.bill, int amount = 250000}) =>
    DueItem(key: key, title: 'Listrik', amount: amount, dueDate: due, kind: kind);

void main() {
  group('planReminders', () {
    test('H-3 dan hari H jam 09.00, urut waktu', () {
      final plans = planReminders([item(DateTime(2026, 12, 20))], DateTime(2026, 12, 10, 8));
      expect(plans.map((p) => p.when), [DateTime(2026, 12, 17, 9), DateTime(2026, 12, 20, 9)]);
      expect(plans.first.title, 'Listrik jatuh tempo 3 hari lagi');
      expect(plans.first.body, 'Tagihan Rp 250.000, tanggal 20 Des. Siapin dananya ya!');
      expect(plans.last.title, 'Hari ini bayar Listrik');
      expect(plans.last.body, contains('Rp 250.000'));
    });

    test('jam pada dueDate diabaikan; jam bisa diubah', () {
      final plans = planReminders([item(DateTime(2026, 12, 20, 23, 59))], DateTime(2026, 12, 1), hour: 7);
      expect(plans.map((p) => p.when), [DateTime(2026, 12, 17, 7), DateTime(2026, 12, 20, 7)]);
    });

    test('waktu yang sudah lewat dibuang', () {
      // H-3 (17 Des 09.00) lewat, hari H masih nanti.
      expect(planReminders([item(DateTime(2026, 12, 20))], DateTime(2026, 12, 18)).length, 1);
      // Tepat jam 09.00 hari H dianggap lewat.
      expect(planReminders([item(DateTime(2026, 12, 20))], DateTime(2026, 12, 20, 9)), isEmpty);
      // Jatuh tempo kemarin.
      expect(planReminders([item(DateTime(2026, 12, 9))], DateTime(2026, 12, 10)), isEmpty);
    });

    test('H-3 lintas bulan dan tahun', () {
      final jan = planReminders([item(DateTime(2027, 1, 2))], DateTime(2026, 12, 1));
      expect(jan.first.when, DateTime(2026, 12, 30, 9));
      final mar = planReminders([item(DateTime(2026, 3, 1))], DateTime(2026, 1, 1));
      expect(mar.first.when, DateTime(2026, 2, 26, 9)); // 2026 bukan kabisat
      final marLeap = planReminders([item(DateTime(2028, 3, 1))], DateTime(2028, 1, 1));
      expect(marLeap.first.when, DateTime(2028, 2, 27, 9));
    });

    test('id stabil, beda per offset & per kunci', () {
      final a = planReminders([item(DateTime(2026, 12, 20))], DateTime(2026, 12, 1));
      final b = planReminders([item(DateTime(2027, 1, 20))], DateTime(2026, 12, 1));
      expect(a.map((p) => p.id), b.map((p) => p.id));
      expect(a[0].id, isNot(a[1].id));
      expect(reminderId('bill:1', 0), isNot(reminderId('bill:2', 0)));
      expect(reminderId('bill:1', 3), reminderId('bill:1', 3));
      expect(reminderId('debt:99', 3), greaterThanOrEqualTo(0));
      expect(reminderId('debt:99', 3), lessThan(1 << 31));
    });

    test('teks per jenis', () {
      final now = DateTime(2026, 12, 1);
      final debt = planReminders(
          [DueItem(key: 'debt:1', title: 'Utang ke Budi', amount: 50000, dueDate: DateTime(2026, 12, 20), kind: DueKind.debt)],
          now);
      expect(debt.first.title, 'Utang ke Budi jatuh tempo 3 hari lagi');
      expect(debt.last.title, 'Utang ke Budi jatuh tempo hari ini');
      expect(debt.last.body, 'Sisa Rp 50.000. Yuk diberesin hari ini!');
      final pl = planReminders(
          [DueItem(key: 'paylater:3', title: 'SPayLater', amount: 1250000, dueDate: DateTime(2026, 12, 5), kind: DueKind.paylater)],
          now);
      expect(pl.first.title, 'Tagihan SPayLater 3 hari lagi');
      expect(pl.first.body, 'Utang Rp 1.250.000, jatuh tempo 5 Des. Siapin dananya biar nggak kena denda!');
      expect(pl.last.title, 'Hari ini bayar tagihan SPayLater');
    });

    test('banyak item digabung & diurutkan', () {
      final plans = planReminders([
        item(DateTime(2026, 12, 25), key: 'bill:1'),
        item(DateTime(2026, 12, 15), key: 'bill:2'),
      ], DateTime(2026, 12, 10));
      expect(plans.map((p) => p.when), [
        DateTime(2026, 12, 12, 9),
        DateTime(2026, 12, 15, 9),
        DateTime(2026, 12, 22, 9),
        DateTime(2026, 12, 25, 9),
      ]);
    });
  });

  group('nextMonthlyDueDate', () {
    test('bulan ini kalau belum lewat (termasuk hari ini)', () {
      expect(nextMonthlyDueDate(15, DateTime(2026, 12, 10, 20)), DateTime(2026, 12, 15));
      expect(nextMonthlyDueDate(10, DateTime(2026, 12, 10, 20)), DateTime(2026, 12, 10));
    });

    test('lewat → bulan depan, lintas tahun', () {
      expect(nextMonthlyDueDate(5, DateTime(2026, 12, 10)), DateTime(2027, 1, 5));
    });

    test('tanggal 31 dijepit ke akhir bulan (Feb, Apr)', () {
      expect(nextMonthlyDueDate(31, DateTime(2026, 2, 1)), DateTime(2026, 2, 28));
      expect(nextMonthlyDueDate(31, DateTime(2028, 2, 1)), DateTime(2028, 2, 29));
      expect(nextMonthlyDueDate(31, DateTime(2026, 4, 3)), DateTime(2026, 4, 30));
      expect(nextMonthlyDueDate(31, DateTime(2026, 1, 31)), DateTime(2026, 1, 31));
      // 31 Jan lewat → Feb dijepit 28.
      expect(nextMonthlyDueDate(30, DateTime(2026, 1, 31)), DateTime(2026, 2, 28));
    });

    test('H-3 dari jatuh tempo 31 yang dijepit ke 28 Feb', () {
      final due = nextMonthlyDueDate(31, DateTime(2026, 2, 1));
      final plans = planReminders([item(due)], DateTime(2026, 2, 1));
      expect(plans.map((p) => p.when), [DateTime(2026, 2, 25, 9), DateTime(2026, 2, 28, 9)]);
    });
  });

  test('NoopReminderService aman dipanggil', () async {
    const s = NoopReminderService();
    await s.initialize();
    await s.syncAll([item(DateTime(2026, 12, 20))]);
    await s.cancelAll();
    expect(await s.requestPermission(), isFalse);
  });

  test('Q3-12: pengingat tidak tampil di layar kunci aman (nominal tersembunyi)', () {
    final android = LocalNotificationReminderService.notificationDetails.android!;
    expect(android.visibility, NotificationVisibility.secret);
    expect(android.channelId, 'pengingat_tagihan');
  });
}
