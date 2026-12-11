// "Hapus semua data" (Q3-5, PRD §6.11): tombol hapus hanya aktif setelah
// ketik persis HAPUS, service dipanggil, app kembali ke Intro seperti
// instalasi baru. Plus layout sheet di HP kecil & besar.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/account/data_wipe_controller.dart';
import 'package:dompetku/features/lock/app_lock_controller.dart';
import 'package:dompetku/services/data_wipe_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../lock/lock_harness.dart';
import 'account_test_utils.dart';

class _FakeWipe implements DataWipeService {
  _FakeWipe([this.result = const {}]);
  Set<WipeStep> result;
  int calls = 0;

  @override
  Future<Set<WipeStep>> wipeAll() async {
    calls++;
    return result;
  }
}

Future<void> _typeAndWipe(WidgetTester tester) async {
  await tester.enterText(_field, 'HAPUS');
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('wipe-confirm')));
  await tester.tap(find.byKey(const Key('wipe-confirm')));
  await tester.pumpAndSettle();
}

final _field = find.descendant(of: find.byKey(const Key('wipe-field')), matching: find.byType(TextField));

BrutalButton _confirm(WidgetTester tester) => tester.widget<BrutalButton>(find.byKey(const Key('wipe-confirm')));

void main() {
  test('canConfirmWipe hanya untuk HAPUS persis', () {
    expect(canConfirmWipe('HAPUS'), isTrue);
    for (final t in ['', 'hapus', 'Hapus', 'HAPUS ', ' HAPUS', 'HAPU', 'HAPUSS']) {
      expect(canConfirmWipe(t), isFalse, reason: '"$t"');
    }
  });

  testWidgets('tombol aktif hanya setelah ketik HAPUS; Batal tidak menghapus', (tester) async {
    final wipe = _FakeWipe();
    final c = await pumpRouterApp(tester,
        initialLocation: AppRoutes.account, overrides: [dataWipeServiceProvider.overrideWithValue(wipe)]);
    await tapRow(tester, menuRow('Hapus semua data'));
    expect(find.text('Hapus semua data?'), findsOneWidget);
    expect(_confirm(tester).onPressed, isNull);

    for (final t in ['hapus', 'HAPU', 'HAPUS!']) {
      await tester.enterText(_field, t);
      await tester.pump();
      expect(_confirm(tester).onPressed, isNull, reason: t);
    }
    await tester.enterText(_field, 'HAPUS');
    await tester.pump();
    expect(_confirm(tester).onPressed, isNotNull);

    await tester.tap(inSheet(find.widgetWithText(BrutalButton, 'Batal')));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(wipe.calls, 0);
    expect(c.read(appLockProvider).needsSetup, isFalse);

    // Buka lagi, ketik HAPUS, hapus → service dipanggil, app kembali "baru".
    await tapRow(tester, menuRow('Hapus semua data'));
    expect(_confirm(tester).onPressed, isNull, reason: 'teks tidak tersisa dari sheet sebelumnya');
    await tester.enterText(_field, 'HAPUS');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('wipe-confirm')));
    await tester.tap(find.byKey(const Key('wipe-confirm')));
    await tester.pumpAndSettle();
    expect(wipe.calls, 1);
    expect(find.byType(BrutalSheet), findsNothing);
    expect(c.read(appLockProvider).needsSetup, isTrue);
    expect(c.read(appLockProvider).isLocked, isTrue);
  });

  // QA H-2: DB (atau PIN) gagal dihapus → jangan ke Intro, tetap di Akun.
  for (final failed in const [
    {WipeStep.database},
    {WipeStep.secureStorage},
  ]) {
    testWidgets('gagal ${failed.first.name} → tetap di Akun, pesan error, bisa coba lagi', (tester) async {
      final wipe = _FakeWipe(failed);
      final c = await pumpRouterApp(tester,
          initialLocation: AppRoutes.account, overrides: [dataWipeServiceProvider.overrideWithValue(wipe)]);
      await tapRow(tester, menuRow('Hapus semua data'));
      await _typeAndWipe(tester);
      expect(wipe.calls, 1);
      expect(find.byType(BrutalSheet), findsOneWidget, reason: 'sheet tetap terbuka');
      expect(find.byKey(const Key('wipe-error')), findsOneWidget);
      expect(find.text(wipeFailedMessage), findsWidgets);
      expect(c.read(appLockProvider).needsSetup, isFalse);
      expect(currentPath(c), AppRoutes.account);
      // Coba lagi: tombol masih aktif; kali ini berhasil → ke alur baru.
      expect(_confirm(tester).onPressed, isNotNull);
      wipe.result = const {};
      await tester.tap(find.byKey(const Key('wipe-confirm')));
      await tester.pumpAndSettle();
      expect(wipe.calls, 2);
      expect(c.read(appLockProvider).needsSetup, isTrue);
      await tester.pump(AppDuration.undo);
    });
  }

  testWidgets('gagal langkah kecil (notif/file) → tetap ke alur baru + peringatan', (tester) async {
    final wipe = _FakeWipe({WipeStep.notif, WipeStep.files});
    final c = await pumpRouterApp(tester,
        initialLocation: AppRoutes.account, overrides: [dataWipeServiceProvider.overrideWithValue(wipe)]);
    await tapRow(tester, menuRow('Hapus semua data'));
    await _typeAndWipe(tester);
    expect(find.byType(BrutalSheet), findsNothing);
    expect(c.read(appLockProvider).needsSetup, isTrue);
    expect(c.read(appLockProvider).isLocked, isTrue);
    expect(find.text(wipePartialMessage), findsOneWidget);
    await tester.pump(AppDuration.undo);
    await tester.pumpAndSettle();
  });

  testWidgets('alur penuh: data, PIN & setelan hilang → diarahkan ke Intro', (tester) async {
    final h = LockHarness();
    await h.pin.setPin('123456');
    await h.setBioPref(true);
    await SettingsRepository(h.db).setString(SettingKeys.nickname, 'Ipin');
    await h.pump(tester, initialLocation: AppRoutes.account);
    await enterPin(tester, '123456');
    expect(h.location(), AppRoutes.account);

    await tapRow(tester, menuRow('Hapus semua data'));
    await tester.enterText(_field, 'HAPUS');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('wipe-confirm')));
    await tester.tap(find.byKey(const Key('wipe-confirm')));
    await tester.pumpAndSettle();

    expect(h.location(), AppRoutes.intro);
    expect(h.store.values, isEmpty);
    expect(await h.pin.hasPin(), isFalse);
    expect(await h.bioPref(), isFalse);
    expect(await SettingsRepository(h.db).getString(SettingKeys.nickname), isNull);
    expect((await h.db.select(h.db.wallets).get()).length, 4, reason: 'seed bawaan seperti instalasi baru');
  });

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';
    testWidgets('$name sheet HAPUS: tanpa overflow, tombol hapus terlihat tanpa gulir', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpAccount(tester, size: size);
      await tapRow(tester, menuRow('Hapus semua data'));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BrutalSheet)).top, greaterThanOrEqualTo(24));
      final button = find.byKey(const Key('wipe-confirm'));
      expect(button.hitTestable(), findsOneWidget);
      expect(tester.getRect(button).bottom + AppShadow.l, lessThanOrEqualTo(size.height - 48));
      expectMinTouch(tester, button);
      expectMinTouch(tester, find.byKey(const Key('wipe-field')));
      final batal = inSheet(find.widgetWithText(BrutalButton, 'Batal'));
      expectMinTouch(tester, batal);
      expect(tester.takeException(), isNull);
    });
  }
}
