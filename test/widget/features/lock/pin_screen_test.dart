import 'package:dompetku/app_router.dart';
import 'package:dompetku/features/lock/pin_controller.dart';
import 'package:dompetku/features/lock/pin_screen.dart';
import 'package:dompetku/services/pin_service.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'lock_harness.dart';

final _bioKey = find.byTooltip('Buka pakai sidik jari');

void main() {
  group('Buat PIN', () {
    testWidgets('PIN & konfirmasi cocok → tersimpan, tanpa tanya sidik jari kalau tidak tersedia', (tester) async {
      final h = LockHarness(bioAvailable: false);
      await h.pump(tester);
      expect(find.text('Bikin PIN dulu, yuk'), findsOneWidget);
      expect(find.text('LANGKAH 1/2'), findsOneWidget);

      await enterPin(tester, '135790');
      expect(find.text('Ketik sekali lagi'), findsOneWidget);
      expect(find.text('LANGKAH 2/2'), findsOneWidget);
      expect(await h.pin.hasPin(), isFalse, reason: 'belum disimpan sebelum konfirmasi');

      await enterPin(tester, '135790');
      expect(find.text('PIN aman tersimpan!'), findsOneWidget);
      expect(find.text('Mau buka pakai sidik jari?'), findsNothing);
      expect((await h.pin.verify('135790')).isOk, isTrue);
      expect(h.store.values.values.any((v) => v.contains('135790')), isFalse, reason: 'PIN tidak disimpan polos');

      await tester.tap(find.text('Masuk ke dompetku'));
      await tester.pumpAndSettle();
      expect(h.location(), AppRoutes.home);
      expect(find.byType(PinScreen), findsNothing);
      expect(await h.bioPref(), isFalse);
      expect(h.bio.authCalls, 0);
    });

    testWidgets('konfirmasi beda → pesan ramah + ulang dari awal', (tester) async {
      final h = LockHarness();
      await h.pump(tester);
      await enterPin(tester, '111111');
      await enterPin(tester, '222222');
      expect(find.text(PinMessages.mismatch), findsOneWidget);
      expect(find.text('Bikin PIN dulu, yuk'), findsOneWidget);
      expect(await h.pin.hasPin(), isFalse);

      // Ulang dari awal: PIN pertama yang lama tidak dipakai lagi.
      await enterPin(tester, '222222');
      await enterPin(tester, '222222');
      expect(find.text('PIN aman tersimpan!'), findsOneWidget);
      expect((await h.pin.verify('222222')).isOk, isTrue);
    });

    testWidgets('tombol kembali saat konfirmasi → ketik pertama lagi', (tester) async {
      final h = LockHarness();
      await h.pump(tester);
      expect(find.byTooltip('Ulangi PIN dari awal'), findsNothing);
      await enterPin(tester, '111111');
      expectMinTouch(tester, find.byTooltip('Ulangi PIN dari awal'));
      await tester.tap(find.byTooltip('Ulangi PIN dari awal'));
      await tester.pumpAndSettle();
      expect(find.text('Bikin PIN dulu, yuk'), findsOneWidget);
    });

    testWidgets('sidik jari tersedia → ditanya; Ya → aktif lalu masuk', (tester) async {
      final h = LockHarness(bioAvailable: true);
      await h.pump(tester);
      await enterPin(tester, '246810');
      await enterPin(tester, '246810');
      expect(find.text('Mau buka pakai sidik jari?'), findsOneWidget);
      expect(await h.bioPref(), isFalse, reason: 'tidak boleh aktif otomatis');
      expect(find.text('Masuk ke dompetku'), findsNothing);

      await tester.tap(find.text('Ya, aktifkan'));
      await tester.pumpAndSettle();
      expect(h.bio.authCalls, 1);
      expect(find.text(PinMessages.bioEnabled), findsOneWidget);
      expect(await h.bioPref(), isTrue);

      await tester.tap(find.text('Masuk ke dompetku'));
      await tester.pumpAndSettle();
      expect(h.location(), AppRoutes.home);
    });

    testWidgets('sidik jari ditanya; Nanti saja → tetap mati & langsung masuk', (tester) async {
      final h = LockHarness(bioAvailable: true);
      await h.pump(tester);
      await enterPin(tester, '246810');
      await enterPin(tester, '246810');
      await tester.tap(find.text('Nanti saja'));
      await tester.pumpAndSettle();
      expect(h.location(), AppRoutes.home);
      expect(h.bio.authCalls, 0);
      expect(await h.bioPref(), isFalse);
    });

    testWidgets('Ya tapi sidik jari gagal → tetap mati, tetap bisa masuk', (tester) async {
      final h = LockHarness(bioAvailable: true, bioAuth: false);
      await h.pump(tester);
      await enterPin(tester, '246810');
      await enterPin(tester, '246810');
      await tester.tap(find.text('Ya, aktifkan'));
      await tester.pumpAndSettle();
      expect(find.text(PinMessages.bioNotEnabled), findsOneWidget);
      expect(await h.bioPref(), isFalse);
      await tester.tap(find.text('Masuk ke dompetku'));
      await tester.pumpAndSettle();
      expect(h.location(), AppRoutes.home);
    });
  });

  group('Buka kunci', () {
    testWidgets('PIN benar → beranda; tanpa tombol sidik jari kalau tidak aktif', (tester) async {
      final h = LockHarness(bioAvailable: true);
      await h.pin.setPin('123456');
      await h.pump(tester);
      expect(find.text('Masukkan PIN'), findsOneWidget);
      expect(_bioKey, findsNothing);
      expect(h.bio.authCalls, 0);
      await enterPin(tester, '123456');
      expect(h.location(), AppRoutes.home);
    });

    testWidgets('PIN salah → goyang + sisa kesempatan, kotak dikosongkan', (tester) async {
      final h = LockHarness();
      await h.pin.setPin('123456');
      await h.pump(tester);
      await enterPin(tester, '000000');
      expect(find.text(PinMessages.wrong(4)), findsOneWidget);
      expect(find.bySemanticsLabel('0 dari 6 angka terisi'), findsOneWidget);
      expect(find.byType(PinScreen), findsOneWidget);
      await enterPin(tester, '000001');
      expect(find.text(PinMessages.wrong(3)), findsOneWidget);
      await enterPin(tester, '123456');
      expect(h.location(), AppRoutes.home);
    });

    testWidgets('5× salah → terkunci, hitung mundur, terbuka lagi setelah 30 dtk', (tester) async {
      final h = LockHarness();
      await h.pin.setPin('123456');
      await h.pump(tester);
      for (var i = 0; i < PinService.maxAttempts; i++) {
        await enterPin(tester, '999999');
      }
      expect(find.text('Tunggu sebentar, ya'), findsOneWidget);
      expect(find.text('Kebanyakan salah. Coba lagi dalam 30 detik.'), findsOneWidget);

      // Keypad nonaktif: ketukan tidak mengisi kotak.
      await tester.tap(find.text('1'));
      await tester.pump();
      expect(find.bySemanticsLabel('0 dari 6 angka terisi'), findsOneWidget);

      h.clock.now = h.clock.now.add(const Duration(seconds: 12));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Kebanyakan salah. Coba lagi dalam 18 detik.'), findsOneWidget);

      h.clock.now = h.clock.now.add(const Duration(seconds: 18));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(PinMessages.lockOver), findsOneWidget);
      await enterPin(tester, '123456');
      expect(h.location(), AppRoutes.home);
    });

    testWidgets('layar dibuka saat masih terkunci → langsung hitung mundur', (tester) async {
      final h = LockHarness();
      await h.pin.setPin('123456');
      for (var i = 0; i < PinService.maxAttempts; i++) {
        await h.pin.verify('000000');
      }
      h.clock.now = h.clock.now.add(const Duration(seconds: 5));
      await h.pump(tester);
      expect(find.text('Kebanyakan salah. Coba lagi dalam 25 detik.'), findsOneWidget);
      h.clock.now = h.clock.now.add(const Duration(seconds: 25));
      await tester.pump(const Duration(seconds: 1));
      await enterPin(tester, '123456');
      expect(h.location(), AppRoutes.home);
    });

    testWidgets('sidik jari aktif → diminta otomatis, sukses → beranda + reset salah', (tester) async {
      final h = LockHarness(bioAvailable: true);
      await h.pin.setPin('123456');
      await h.pin.verify('000000');
      await h.setBioPref(true);
      await h.pump(tester);
      expect(h.bio.authCalls, 1);
      expect(h.location(), AppRoutes.home);
      expect((await h.pin.lockState()).failedAttempts, 0);
    });

    testWidgets('sidik jari batal → tetap di PIN, tombol sidik jari ada, PIN tetap bisa', (tester) async {
      final h = LockHarness(bioAvailable: true, bioAuth: false);
      await h.pin.setPin('123456');
      await h.setBioPref(true);
      await h.pump(tester);
      expect(h.bio.authCalls, 1);
      expect(find.byType(PinScreen), findsOneWidget);
      expect(_bioKey, findsOneWidget);
      expectMinTouch(tester, _bioKey);

      await tester.tap(_bioKey);
      await tester.pumpAndSettle();
      expect(h.bio.authCalls, 2);
      expect(find.text(PinMessages.bioFailed), findsOneWidget);

      h.bio.authResult = true;
      await tester.tap(_bioKey);
      await tester.pumpAndSettle();
      expect(h.location(), AppRoutes.home);
    });

    testWidgets('sidik jari aktif tapi perangkat tidak tersedia → tidak diminta', (tester) async {
      final h = LockHarness(bioAvailable: false);
      await h.pin.setPin('123456');
      await h.setBioPref(true);
      await h.pump(tester);
      expect(h.bio.authCalls, 0);
      expect(_bioKey, findsNothing);
    });

    testWidgets('tombol back tidak melewati kunci', (tester) async {
      final h = LockHarness();
      await h.pin.setPin('123456');
      await h.pump(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PinScreen), findsOneWidget);
      expect(h.location(), AppRoutes.lock);
    });

    testWidgets('route lain dialihkan ke /lock selama terkunci', (tester) async {
      final h = LockHarness();
      await h.pin.setPin('123456');
      await h.pump(tester, initialLocation: AppRoutes.stats);
      expect(find.byType(PinScreen), findsOneWidget);
      await enterPin(tester, '123456');
      expect(h.location(), AppRoutes.stats, reason: 'kembali ke tab yang diminta');
    });
  });

  testWidgets('aksesibilitas: label kotak PIN, target sentuh keypad, tanpa tombol bersarang', (tester) async {
    final handle = tester.ensureSemantics();
    final h = LockHarness();
    await h.pin.setPin('123456');
    await h.pump(tester);
    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(find.bySemanticsLabel('3 dari 6 angka terisi'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus'));
    await tester.pump();
    expect(find.bySemanticsLabel('2 dari 6 angka terisi'), findsOneWidget);
    expectMinTouch(tester, find.byTooltip('Hapus'));
    expectNoNestedButtons(tester);
    final sub = tester.getSemantics(find.text('Halo lagi! Dompi udah nungguin.'));
    expect(sub.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
    handle.dispose();
  });
}
