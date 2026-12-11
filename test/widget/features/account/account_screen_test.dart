// Layar Akun lengkap (T-36, PRD §6.11): profil, menu & navigasi, catat
// otomatis hanya di Android, sakelar pengingat, sheet periode budget.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/account/account_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'account_test_utils.dart';

String _preview(WidgetTester tester) => tester
    .widgetList<Text>(find.descendant(of: find.byKey(const Key('period-preview')), matching: find.byType(Text)))
    .last
    .data!;

void main() {
  testWidgets('profil: nama panggilan, streak, jumlah dompet', (tester) async {
    final c = await pumpAccount(tester);
    await c.read(settingsRepositoryProvider).setString(SettingKeys.nickname, 'Ipin');
    await tester.pumpAndSettle();
    expect(find.text('Ipin'), findsOneWidget);
    expect(find.text('IP'), findsOneWidget);
    // Seed default: 4 dompet, belum ada transaksi.
    expect(find.text('0 hari beruntun · 4 dompet'), findsOneWidget);
  });

  testWidgets('semua grup & menu tampil; mode gelap "segera"', (tester) async {
    await pumpAccount(tester);
    for (final title in ['OTOMATIS', 'KEAMANAN & TAMPILAN', 'DATA', 'KELOLA']) {
      await tester.scrollUntilVisible(find.text(title), 150, scrollable: accountScrollable);
      expect(find.text(title), findsOneWidget);
    }
    tester.state<ScrollableState>(accountScrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    for (final label in [
      'Pengingat tagihan',
      'Periode budget',
      'Ubah PIN',
      'Mode gelap',
      'Backup & pulihkan',
      'Export Excel / PDF',
      'Kelola kategori',
      'Tagihan rutin',
      'Utang & piutang',
      'Hapus semua data',
      'Dompet',
      'Riwayat',
    ]) {
      await tester.scrollUntilVisible(menuRow(label), 150, scrollable: accountScrollable);
      expect(menuRow(label), findsOneWidget, reason: label);
    }
    // Hanya Mode gelap yang masih "segera"; Ubah PIN sudah bisa diketuk.
    await tester.scrollUntilVisible(menuRow('Mode gelap'), -150, scrollable: accountScrollable);
    expect(find.descendant(of: menuRow('Mode gelap'), matching: find.text('SEGERA')), findsOneWidget);
    expect(find.descendant(of: menuRow('Ubah PIN'), matching: find.text('SEGERA')), findsNothing);
  });

  testWidgets('catat otomatis tersembunyi di non-Android', (tester) async {
    await pumpAccount(tester, flavor: AppFlavor.full);
    expect(menuRow('Catat otomatis'), findsNothing);
  });

  testWidgets('lite: catat otomatis tersembunyi walau Android', (tester) async {
    await pumpAccount(tester, android: true);
    expect(menuRow('Catat otomatis'), findsNothing);
    // Grup OTOMATIS tetap ada (pengingat & periode budget).
    expect(menuRow('Pengingat tagihan'), findsOneWidget);
  });

  testWidgets('full + Android: catat otomatis → layar Catat otomatis', (tester) async {
    final c = await pumpAccount(tester, android: true, flavor: AppFlavor.full);
    expect(menuRow('Catat otomatis'), findsOneWidget);
    await tapRow(tester, menuRow('Catat otomatis'));
    expect(currentPath(c), AppRoutes.autoCapture);
  });

  for (final (label, route) in [
    ('Export Excel / PDF', AppRoutes.export),
    ('Kelola kategori', AppRoutes.categories),
    ('Tagihan rutin', AppRoutes.bills),
    ('Utang & piutang', AppRoutes.debts),
    ('Backup & pulihkan', AppRoutes.backup),
    ('Dompet', AppRoutes.wallets),
    ('Riwayat', AppRoutes.history),
  ]) {
    testWidgets('$label → $route', (tester) async {
      final c = await pumpAccount(tester, size: const Size(390, 900));
      await tapRow(tester, menuRow(label));
      expect(currentPath(c), route);
    });
  }

  testWidgets('sakelar pengingat: minta izin lalu tersimpan', (tester) async {
    final reminders = FakeReminderService();
    final c = await pumpAccount(tester, reminders: reminders);
    final toggle = find.byWidgetPredicate((w) => w is BrutalToggle && w.semanticLabel == 'Pengingat tagihan');
    expect(tester.widget<BrutalToggle>(toggle).value, isFalse);
    expectMinTouch(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(reminders.permissionAsks, 1);
    expect(await c.read(settingsRepositoryProvider).getBool(SettingKeys.billReminderEnabled), isTrue);
    expect(tester.widget<BrutalToggle>(toggle).value, isTrue);
  });

  testWidgets('sakelar pengingat: izin ditolak → tetap mati', (tester) async {
    final reminders = FakeReminderService()..permission = false;
    final c = await pumpAccount(tester, reminders: reminders);
    final toggle = find.byWidgetPredicate((w) => w is BrutalToggle && w.semanticLabel == 'Pengingat tagihan');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(await c.read(settingsRepositoryProvider).getBool(SettingKeys.billReminderEnabled), isNot(isTrue));
    expect(tester.widget<BrutalToggle>(toggle).value, isFalse);
  });

  testWidgets('periode budget: pratinjau berubah per mode, simpan tanggal tetap 25', (tester) async {
    final c = await pumpAccount(tester);
    expect(find.text('Otomatis saat gaji masuk'), findsOneWidget, reason: 'sub baris = mode bawaan');
    await tapRow(tester, menuRow('Periode budget'));
    expect(inSheet(find.text('Periode budget')), findsOneWidget);
    // Bawaan gaji, belum ada Gaji → 1 Des – ±30 Des.
    expect(_preview(tester), 'Periode 1 Des – ±30 Des');

    await tester.tap(find.byKey(const ValueKey('period-lastWorkday')));
    await tester.pumpAndSettle();
    // Hari kerja terakhir Nov = Senin 30; Des = Kamis 31.
    expect(_preview(tester), 'Periode 30 Nov – 30 Des');

    await tester.tap(find.byKey(const ValueKey('period-fixedDay')));
    await tester.pumpAndSettle();
    expect(_preview(tester), 'Periode 1 Des – 31 Des');
    await tester.ensureVisible(find.byKey(const Key('period-day')));
    await tester.tap(find.byKey(const Key('period-day')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-28')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-29')), findsNothing, reason: 'maks tgl 28');
    await tester.tap(find.byKey(const ValueKey('day-25')));
    await tester.pumpAndSettle();
    expect(find.text('Mulai tgl 25'), findsOneWidget);
    expect(_preview(tester), 'Periode 25 Nov – 24 Des');

    // Belum disimpan → setting tetap bawaan.
    expect(await c.read(settingsRepositoryProvider).getBudgetPeriodSettings(), BudgetPeriodSettings.defaults);
    final save = inSheet(find.widgetWithText(BrutalButton, 'Simpan'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text(budgetPeriodSavedMessage), findsOneWidget);
    expect(await c.read(settingsRepositoryProvider).getBudgetPeriodSettings(),
        const BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: 25));
    expect(find.text('Tanggal tetap · tgl 25'), findsOneWidget);
  });

  testWidgets('periode budget: tutup tanpa simpan → setting tidak berubah', (tester) async {
    final c = await pumpAccount(tester);
    await tapRow(tester, menuRow('Periode budget'));
    await tester.tap(find.byKey(const ValueKey('period-lastWorkday')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 40)); // ketuk latar → sheet tertutup
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(await c.read(settingsRepositoryProvider).getBudgetPeriodSettings(), BudgetPeriodSettings.defaults);
  });

  testWidgets('aksesibilitas: tanpa tombol bersarang, target sentuh ≥ 44', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpAccount(tester, android: true);
    expectNoNestedButtons(tester);
    await tapRow(tester, menuRow('Periode budget'));
    expectNoNestedButtons(tester);
    for (final m in ['salary', 'lastWorkday', 'fixedDay']) {
      expectMinTouch(tester, find.byKey(ValueKey('period-$m')));
    }
    semantics.dispose();
  });
}
