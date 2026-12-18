// Helper bersama test layar Tagihan rutin.
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/bills/bills_screen.dart';
import 'package:dompetku/services/reminders/reminder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Seed: dompet 1 Cash, 2 BCA, 3 GoPay, 4 Dana; kategori 1 Makan … 3 Kos.
const bcaId = 2;
const kosId = 3;

class FakeReminderService implements ReminderService {
  bool permission = true;
  int permissionAsks = 0;
  final synced = <List<DueItem>>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return permission;
  }

  @override
  Future<void> syncAll(List<DueItem> items) async => synced.add(items);

  @override
  Future<void> cancelAll() async => synced.add(const []);
}

Future<int> addBill(ProviderContainer c, String name, int amount, int day, {int? categoryId = kosId}) =>
    c.read(recurringBillRepositoryProvider)
        .add(name: name, amount: amount, walletId: bcaId, dayOfMonth: day, categoryId: categoryId);

Future<ProviderContainer> pumpBills(
  WidgetTester tester, {
  Future<void> Function(ProviderContainer c)? seed,
  FakeReminderService? reminders,
  Size size = const Size(390, 844),
}) async {
  final c = await pumpApp(
    tester,
    const BillsScreen(),
    size: size,
    overrides: [reminderServiceProvider.overrideWithValue(reminders ?? FakeReminderService())],
  );
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
  return c;
}

Finder inSheet(Finder f) => find.descendant(of: find.byType(BrutalSheet), matching: f);

Finder fieldOf(String label) =>
    find.descendant(of: find.widgetWithText(BrutalTextField, label), matching: find.byType(TextField));

final mainScrollable = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// Gulir sampai [f] terlihat lalu ketuk.
Future<void> tapVisible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) await tester.scrollUntilVisible(f, 200, scrollable: mainScrollable);
  // Field yang masih fokus menarik gulir balik ke dirinya; lepas fokus dulu.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

Future<RecurringBill?> billNamed(ProviderContainer c, String name) {
  final db = c.read(dbProvider);
  return (db.select(db.recurringBills)..where((b) => b.name.equals(name))).getSingleOrNull();
}

Future<bool?> reminderSetting(ProviderContainer c) =>
    c.read(settingsRepositoryProvider).getBool(SettingKeys.billReminderEnabled);
