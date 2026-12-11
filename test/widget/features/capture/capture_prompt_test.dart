// Kartu "Catat transaksi ini?" di shell (draft dari clipboard / Share
// Sheet): tampil di tab mana pun, pilih dompet, Simpan / Ubah / Abaikan,
// tidak muncul di atas layar PIN, label sumber di daftar draft Beranda.
import 'dart:async';

import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/models.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/capture/capture_prompt_controller.dart';
import 'package:dompetku/features/capture/widgets/capture_prompt.dart';
import 'package:dompetku/features/home/widgets/notif_draft_card.dart';
import 'package:dompetku/features/lock/app_lock_controller.dart';
import 'package:dompetku/features/lock/pin_screen.dart';
import 'package:dompetku/services/capture/capture_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../lock/lock_harness.dart';
import 'capture_test_utils.dart';

const _cash = 1, _gopay = 3, _makan = 1;

final _prompt = find.byType(CapturePromptSheet);
Finder _inPrompt(Finder f) => find.descendant(of: _prompt, matching: f);

Future<(ProviderContainer, FakeCaptureService)> _pumpShell(WidgetTester tester,
    {String location = AppRoutes.home, Size size = const Size(390, 844)}) async {
  final capture = FakeCaptureService();
  final c = await pumpRouterApp(tester,
      initialLocation: location, size: size, overrides: [captureServiceProvider.overrideWithValue(capture)]);
  return (c, capture);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

NotifDraftView _view(int id) => NotifDraftView(
      NotifDraft(
        id: id,
        packageName: kClipboardSource,
        title: '',
        body: '',
        postedAt: DateTime(2026, 12, 8),
        type: TxType.expense,
        amount: 1000,
        status: NotifDraftStatus.pending,
        dedupeKey: '$id',
        createdAt: DateTime(2026, 12, 8),
      ),
      null,
      null,
    );

void main() {
  group('pickPrompt', () {
    test('ambil id pertama yang sudah pending, sisanya tetap antre', () {
      final r = pickPrompt([5, 6], [_view(6), _view(5)]);
      expect(r.show?.id, 5);
      expect(r.rest, [6]);
    });

    test('id belum muncul di daftar tetap ditunggu', () {
      final r = pickPrompt([9], [_view(4)]);
      expect(r.show, isNull);
      expect(r.rest, [9]);
    });

    test('id lebih kecil dari draft pending terbaru tapi tidak ada = sudah diproses → dibuang', () {
      final r = pickPrompt([3, 7], [_view(7)]);
      expect(r.show?.id, 7);
      expect(r.rest, isEmpty);
    });
  });

  testWidgets('clipboard: kartu tampil di tab Statistik, pilih dompet + kategori lewat Ubah → tersimpan',
      (tester) async {
    final (c, capture) = await _pumpShell(tester, location: AppRoutes.stats);
    final id = await insertCaptureDraft(c);
    capture.emit(id);
    await tester.pumpAndSettle();

    expect(_prompt, findsOneWidget);
    expect(find.text(CapturePromptSheet.title), findsOneWidget);
    expect(_inPrompt(find.text('Dari clipboard')), findsOneWidget);
    expect(_inPrompt(find.text('Pengeluaran Rp 25.000 ke KOPI KENANGAN')), findsOneWidget);
    expect(_inPrompt(find.text('Masuk ke dompet mana?')), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('card-wallet-$_gopay')));
    // Kategori belum ada → Simpan membuka Ubah dengan dompet terpilih.
    await _tap(tester, _inPrompt(find.widgetWithText(BrutalButton, 'Simpan')));
    expect(find.text('Ubah sebelum simpan'), findsOneWidget);
    final gopayChip = tester.widget<BrutalChip>(find.byKey(const ValueKey('draft-wallet-$_gopay')));
    expect(gopayChip.selected, isTrue);
    await _tap(tester, find.byKey(const ValueKey('draft-cat-$_makan')));
    await _tap(tester,
        find.descendant(of: find.byType(BrutalSheet).last, matching: find.widgetWithText(BrutalButton, 'Simpan')));

    expect(_prompt, findsNothing, reason: 'kartu tertutup setelah tersimpan');
    expect(find.byType(BrutalSheet), findsNothing);
    final tx = (await allTransactions(c)).single;
    expect(tx.walletId, _gopay);
    expect(tx.categoryId, _makan);
    expect(tx.amount, 25000);
    expect(tx.source, TxSource.auto);
    expect(await draftStatus(c, id), NotifDraftStatus.saved);
    expect(find.text(NotifDraftCard.savedMessage), findsOneWidget);
  });

  testWidgets('share + kategori tebakan: pilih dompet lalu Simpan 1 ketukan', (tester) async {
    final (c, capture) = await _pumpShell(tester);
    final id = await insertCaptureDraft(c, source: kShareSource, categoryId: _makan);
    capture.emit(id);
    await tester.pumpAndSettle();
    expect(_inPrompt(find.text('Dari Share')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('card-wallet-$_cash')));
    await _tap(tester, _inPrompt(find.widgetWithText(BrutalButton, 'Simpan')));
    expect(_prompt, findsNothing);
    final tx = (await allTransactions(c)).single;
    expect(tx.walletId, _cash);
    expect(tx.categoryId, _makan);
  });

  testWidgets('Abaikan: draft di-dismiss, kartu tidak muncul lagi', (tester) async {
    final (c, capture) = await _pumpShell(tester);
    final id = await insertCaptureDraft(c);
    capture.emit(id);
    await tester.pumpAndSettle();
    await _tap(tester, _inPrompt(find.widgetWithText(BrutalButton, 'Abaikan')));
    expect(_prompt, findsNothing);
    expect(await draftStatus(c, id), NotifDraftStatus.dismissed);
    expect(await allTransactions(c), isEmpty);
    expect(find.text('Oke, transaksi ini nggak dicatat.'), findsOneWidget);
    // Id yang sama dipancarkan lagi → tidak ditawarkan (sudah bukan pending).
    capture.emit(id);
    await tester.pumpAndSettle();
    expect(_prompt, findsNothing);
    expect(find.byType(NotifDraftCard), findsNothing, reason: 'tidak ada di Beranda');
  });

  testWidgets('tutup sheet tanpa memilih: draft tetap di daftar Beranda dengan label sumber', (tester) async {
    final (c, capture) = await _pumpShell(tester);
    final id = await insertCaptureDraft(c, source: kShareSource);
    capture.emit(id);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(195, 40)); // ketuk latar → tutup
    await tester.pumpAndSettle();
    expect(_prompt, findsNothing);
    expect(find.byType(NotifDraftCard), findsOneWidget);
    expect(find.text('Dari Share'), findsOneWidget);
    expect(find.textContaining(kShareSource), findsNothing, reason: 'bukan nama paket mentah');
  });

  testWidgets('beberapa draft beruntun ditawarkan satu per satu', (tester) async {
    final (c, capture) = await _pumpShell(tester);
    final a = await insertCaptureDraft(c, amount: 1000);
    final b = await insertCaptureDraft(c, amount: 2000);
    capture
      ..emit(a)
      ..emit(b);
    await tester.pumpAndSettle();
    expect(_prompt, findsOneWidget);
    expect(_inPrompt(find.textContaining('Rp 1.000')), findsOneWidget);
    await _tap(tester, _inPrompt(find.widgetWithText(BrutalButton, 'Abaikan')));
    expect(_prompt, findsOneWidget);
    expect(_inPrompt(find.textContaining('Rp 2.000')), findsOneWidget);
  });

  testWidgets('tidak muncul di atas layar PIN; tampil setelah masuk shell', (tester) async {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final (c, capture) = await _pumpShell(tester, location: AppRoutes.lock);
    // Di app asli routerProvider menjaga antrean tetap hidup sejak start.
    c.listen(capturePromptQueueProvider, (_, __) {});
    final id = await insertCaptureDraft(c);
    capture.emit(id);
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsOneWidget);
    expect(_prompt, findsNothing);

    c.read(routerProvider).go(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(_prompt, findsOneWidget);
  });

  testWidgets('Share bukan transaksi: pesan CaptureService jadi snackbar', (tester) async {
    final messages = StreamController<String>();
    addTearDown(messages.close);
    final capture = FakeCaptureService();
    await pumpRouterApp(tester, overrides: [
      captureServiceProvider.overrideWithValue(capture),
      captureMessagesProvider.overrideWith((_) => messages.stream),
    ]);
    messages.add(kCaptureNotFoundMessage);
    await tester.pumpAndSettle();
    expect(find.text(kCaptureNotFoundMessage), findsOneWidget);
    expect(_prompt, findsNothing);
  });

  testWidgets('pesan Share sebelum shell terpasang tetap tampil setelah masuk shell', (tester) async {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final messages = StreamController<String>();
    addTearDown(messages.close);
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.lock, overrides: [
      captureServiceProvider.overrideWithValue(FakeCaptureService()),
      captureMessagesProvider.overrideWith((_) => messages.stream),
    ]);
    // Di app asli routerProvider menjaga antrean pesan tetap hidup sejak start.
    c.listen(captureMessageQueueProvider, (_, __) {});
    messages.add(kCaptureNotFoundMessage);
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsOneWidget);
    expect(find.text(kCaptureNotFoundMessage), findsNothing);

    c.read(routerProvider).go(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(find.text(kCaptureNotFoundMessage), findsOneWidget);
    expect(c.read(captureMessageQueueProvider), isEmpty);
  });

  testWidgets('sheet terbuka lalu app terkunci: sheet hilang, tidak di atas PIN; draft tetap ada', (tester) async {
    final h = LockHarness();
    await h.pin.setPin('123456');
    final capture = FakeCaptureService();
    final c = await pumpRouterApp(tester,
        initialLocation: AppRoutes.lock,
        lockGuard: true,
        db: h.db,
        clock: h.clock.call,
        overrides: [...h.overrides, captureServiceProvider.overrideWithValue(capture)]);
    await enterPin(tester, '123456');
    expect(find.byType(PinScreen), findsNothing);

    final id = await insertCaptureDraft(c);
    capture.emit(id);
    await tester.pumpAndSettle();
    expect(_prompt, findsOneWidget);

    c.read(appLockProvider).lock();
    await tester.pumpAndSettle();
    expect(find.byType(PinScreen), findsOneWidget);
    expect(_prompt, findsNothing);
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text(CapturePromptSheet.title), findsNothing);

    await enterPin(tester, '123456');
    expect(find.byType(PinScreen), findsNothing);
    expect(await draftStatus(c, id), NotifDraftStatus.pending);
    expect(find.byType(NotifDraftCard), findsOneWidget, reason: 'draft tetap di Beranda');
    expect(await allTransactions(c), isEmpty);
  });
}
