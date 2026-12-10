// Helper bersama test layar Utang & piutang.
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/debts/debts_screen.dart';
import 'package:dompetku/services/whatsapp_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

/// Launcher WA palsu: catat pesan, hasil bisa diatur.
class FakeWhatsApp implements WhatsAppLauncher {
  final sent = <String>[];
  bool ok = true;

  @override
  Future<bool> send(String text, {String? phone}) async {
    sent.add(text);
    return ok;
  }
}

Future<int> addDebt(
  ProviderContainer c,
  String person,
  int amount, {
  DebtDirection direction = DebtDirection.theyOweMe,
  String note = '',
  DateTime? due,
}) =>
    c.read(debtRepositoryProvider).add(person: person, direction: direction, amount: amount, note: note, dueDate: due);

/// Andi 200rb (dicicil 50rb, jatuh tempo 11 Des = 3 hari lagi), Rina 100rb
/// (20 Des), Bagas (kamu utang) 100rb (15 Des), Citra lunas 75rb.
Future<void> seedDebts(ProviderContainer c) async {
  final andi = await addDebt(c, 'Andi', 200000, note: 'Patungan tiket konser', due: DateTime(2026, 12, 11));
  await c.read(debtRepositoryProvider).addPayment(andi, 50000, date: DateTime(2026, 12, 5));
  await addDebt(c, 'Rina', 100000, note: 'Pinjam buat bensin', due: DateTime(2026, 12, 20));
  await addDebt(c, 'Bagas', 100000,
      direction: DebtDirection.iOwe, note: 'Talangan makan siang', due: DateTime(2026, 12, 15));
  final citra = await addDebt(c, 'Citra', 75000);
  await c.read(debtRepositoryProvider).markPaid(citra, date: DateTime(2026, 12, 1));
}

/// Pompa layar Utang & piutang (tanpa router) lalu isi data.
Future<ProviderContainer> pumpDebts(
  WidgetTester tester, {
  Future<void> Function(ProviderContainer c)? seed,
  FakeWhatsApp? wa,
  Size size = const Size(390, 844),
}) async {
  final c = await pumpApp(
    tester,
    const DebtsScreen(),
    size: size,
    overrides: [whatsAppLauncherProvider.overrideWithValue(wa ?? FakeWhatsApp())],
  );
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
  return c;
}

Finder buttonLabeled(String semantic) =>
    find.byWidgetPredicate((w) => w is BrutalButton && (w.semanticLabel ?? w.label) == semantic);

Finder inSheet(Finder f) => find.descendant(of: find.byType(BrutalSheet), matching: f);

Finder fieldOf(String label) =>
    find.descendant(of: find.widgetWithText(BrutalTextField, label), matching: find.byType(TextField));

/// Gulir sampai [f] terlihat lalu ketuk. ListView membangun anak secara
/// malas, jadi kalau [f] belum ada di pohon, gulir list utama dulu.
Future<void> tapVisible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) await tester.scrollUntilVisible(f, 200, scrollable: mainScrollable);
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
  }
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

/// List vertikal utama layar (bukan list di dalam sheet).
final mainScrollable = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// Gulir list utama balik ke paling atas (header & tab dibangun lagi).
Future<void> scrollToTop(WidgetTester tester) async {
  tester.state<ScrollableState>(mainScrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await scrollToTop(tester);
  await tester.tap(find.descendant(of: find.byType(BrutalTabs<DebtDirection>), matching: find.textContaining(label)));
  await tester.pumpAndSettle();
}

Future<DebtView> debtOf(ProviderContainer c, String person) async {
  // Query sekali ambil, bukan watchDebts().first: berlangganan lalu batal
  // dari stream Drift di dalam testWidgets bikin pump berikutnya macet.
  final db = c.read(dbProvider);
  final row = await (db.select(db.debts)..where((d) => d.person.equals(person))).getSingle();
  return DebtView(row);
}
