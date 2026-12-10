import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/intro/intro_controller.dart';
import 'package:dompetku/features/intro/intro_screen.dart';
import 'package:dompetku/features/intro/nickname_screen.dart';
import 'package:dompetku/features/lock/pin_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../lock/lock_harness.dart';

Future<String?> _nickname(AppDatabase db) => SettingsRepository(db).getString(SettingKeys.nickname);

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

String _fieldText(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;

/// Instalasi baru → Intro → nama panggilan.
Future<LockHarness> _toNickname(WidgetTester tester) async {
  final h = LockHarness(skipIntro: false);
  await h.pump(tester);
  await _tapText(tester, 'Mulai');
  expect(h.location(), AppRoutes.introName);
  return h;
}

void main() {
  test('cleanNickname: trim, spasi ganda, kosong, batas panjang', () {
    expect(cleanNickname('  Ipin  '), 'Ipin');
    expect(cleanNickname('Ipin   Upin'), 'Ipin Upin');
    expect(cleanNickname('   '), isNull);
    expect(cleanNickname('a' * 30), hasLength(20));
  });

  testWidgets('instalasi baru: intro → nama → buat PIN → Beranda, nama tersimpan', (tester) async {
    final h = LockHarness(skipIntro: false);
    await h.pump(tester);
    expect(h.location(), AppRoutes.intro);
    expect(find.byType(IntroScreen), findsOneWidget);
    expect(find.text('ATUR DUIT TANPA PUSING'), findsOneWidget);
    expect(find.bySemanticsLabel('Duit aman, hidup tenang.'), findsOneWidget);
    expect(find.text('Halo! Aku Dompi,\npenjaga duitmu.'), findsOneWidget);

    await _tapText(tester, 'Mulai');
    expect(find.byType(NicknameScreen), findsOneWidget);
    expect(find.text('LANGKAH 1/3'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Ipin  ');
    await _tapText(tester, 'Lanjut');

    expect(h.location(), AppRoutes.lock);
    expect(find.byType(PinScreen), findsOneWidget);
    expect(find.text('LANGKAH 2/3'), findsOneWidget);
    expect(await _nickname(h.db), 'Ipin');

    await enterPin(tester, '135790');
    expect(find.text('LANGKAH 3/3'), findsOneWidget);
    await enterPin(tester, '135790');
    await _tapText(tester, 'Masuk ke dompetku');
    expect(h.location(), AppRoutes.home);
    expect(find.text('Hai, Ipin!'), findsOneWidget);

    // Setelah PIN ada, intro tidak bisa dibuka lagi.
    h.container.read(routerProvider).go(AppRoutes.introName);
    await tester.pumpAndSettle();
    expect(h.location(), AppRoutes.home);
  });

  testWidgets('PIN sudah ada → buka app langsung kunci PIN, intro dialihkan', (tester) async {
    final h = LockHarness(skipIntro: false);
    await h.pin.setPin('123456');
    await h.pump(tester, initialLocation: AppRoutes.intro);
    expect(h.location(), AppRoutes.lock);
    expect(find.text('Masukkan PIN'), findsOneWidget);
    expect(find.byType(IntroScreen), findsNothing);

    h.container.read(routerProvider).go(AppRoutes.introName);
    await tester.pumpAndSettle();
    expect(h.location(), AppRoutes.lock, reason: 'terkunci → tetap di kunci');

    await enterPin(tester, '123456');
    expect(h.location(), AppRoutes.home);
  });

  testWidgets('Nanti aja → lewati nama, langsung buat PIN', (tester) async {
    final h = await _toNickname(tester);
    await _tapText(tester, 'Nanti aja');
    expect(h.location(), AppRoutes.lock);
    expect(find.text('LANGKAH 2/3'), findsOneWidget);
    expect(await _nickname(h.db), isNull);
  });

  testWidgets('nama kosong → pesan, tetap di langkah nama', (tester) async {
    final h = await _toNickname(tester);
    await tester.enterText(find.byType(TextField), '   ');
    await _tapText(tester, 'Lanjut');
    expect(find.text(NicknameMessages.empty), findsOneWidget);
    expect(h.location(), AppRoutes.introName);
    await tester.enterText(find.byType(TextField), 'I');
    await tester.pump();
    expect(find.text(NicknameMessages.empty), findsNothing);
  });

  testWidgets('back sistem: nama → intro; intro tidak kembali ke kunci', (tester) async {
    final h = await _toNickname(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(h.location(), AppRoutes.intro);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsNothing);
    expect(find.byType(IntroScreen), findsOneWidget);
  });

  testWidgets('tombol kembali di nama → intro (≥ 44 px)', (tester) async {
    final h = await _toNickname(tester);
    expectMinTouch(tester, find.byTooltip('Kembali ke intro'));
    await tester.tap(find.byTooltip('Kembali ke intro'));
    await tester.pumpAndSettle();
    expect(h.location(), AppRoutes.intro);
  });

  testWidgets('back di Buat PIN → nama panggilan, nama terisi ulang', (tester) async {
    final h = await _toNickname(tester);
    await tester.enterText(find.byType(TextField), 'Ipin');
    await _tapText(tester, 'Lanjut');
    expect(h.location(), AppRoutes.lock);

    await tester.tap(find.byTooltip('Kembali ke nama panggilan'));
    await tester.pumpAndSettle();
    expect(h.location(), AppRoutes.introName);
    expect(_fieldText(tester), 'Ipin');

    await _tapText(tester, 'Lanjut');
    await tester.binding.handlePopRoute(); // back sistem juga
    await tester.pumpAndSettle();
    expect(h.location(), AppRoutes.introName);
  });

  testWidgets('keluar sebelum PIN dibuat → intro lagi, nama terisi ulang', (tester) async {
    final h = await _toNickname(tester);
    await tester.enterText(find.byType(TextField), 'Upin');
    await _tapText(tester, 'Lanjut');
    expect(h.location(), AppRoutes.lock);

    // "Buka ulang" app: container & router baru, penyimpanan sama.
    await tester.pumpWidget(const SizedBox());
    await h.pump(tester);
    expect(h.location(), AppRoutes.intro);
    await _tapText(tester, 'Mulai');
    expect(_fieldText(tester), 'Upin');
  });

  testWidgets('aksesibilitas: tanpa tombol bersarang di intro & nama', (tester) async {
    final handle = tester.ensureSemantics();
    final h = LockHarness(skipIntro: false);
    await h.pump(tester);
    expectNoNestedButtons(tester);
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Mulai'));
    await _tapText(tester, 'Mulai');
    expectNoNestedButtons(tester);
    expectMinTouch(tester, find.bySemanticsLabel('Nanti aja'));
    handle.dispose();
  });
}
