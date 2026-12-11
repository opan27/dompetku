// Layar Catat otomatis (T-33 UI): non-Android, status izin + cek ulang saat
// resume, sakelar utama, pilih aplikasi (cari, ikon malas, tebak dompet),
// atur dompet / hapus + Urungkan, rekam notifikasi (jumlah, hapus).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/auto_capture/app_picker_screen.dart';
import 'package:dompetku/features/auto_capture/widgets/source_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'auto_capture_test_utils.dart';

Future<String?> walletOf(ProviderContainer c, String pkg) async {
  final db = c.read(dbProvider);
  final s = await (db.select(db.notifSources)..where((s) => s.packageName.equals(pkg))).getSingleOrNull();
  if (s == null) return 'hilang';
  if (s.walletId == null) return null;
  return (await (db.select(db.wallets)..where((w) => w.id.equals(s.walletId!))).getSingle()).name;
}

Finder toggleOf(String label) =>
    find.byWidgetPredicate((w) => w is BrutalToggle && w.semanticLabel == label);

void main() {
  testWidgets('bukan Android → pesan saja', (tester) async {
    await pumpAutoCapture(tester, listener: FakeNotifListener(isSupported: false));
    expect(find.textContaining('cuma ada di Android'), findsOneWidget);
    expect(find.byKey(const Key('permission-card')), findsNothing);
    expect(find.text('Pilih aplikasi'), findsNothing);
  });

  testWidgets('izin: belum → buka pengaturan → resume → diizinkan', (tester) async {
    final l = FakeNotifListener();
    await pumpAutoCapture(tester, listener: l);
    expect(find.text('BELUM DIIZINKAN'), findsOneWidget);
    await tester.tap(find.widgetWithText(BrutalButton, 'Buka pengaturan'));
    await tester.pumpAndSettle();
    expect(l.settingsOpened, 1);
    l.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('DIIZINKAN'), findsOneWidget);
  });

  testWidgets('sakelar Catat otomatis menyimpan setting + snackbar', (tester) async {
    final c = await pumpAutoCapture(tester, listener: FakeNotifListener(granted: true));
    await tester.tap(toggleOf('Catat otomatis'));
    await tester.pumpAndSettle();
    expect(await c.read(settingsRepositoryProvider).getBool(SettingKeys.autoCaptureEnabled), isTrue);
    expect(find.textContaining('jadi draft di Beranda'), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('pilih aplikasi: cari, pilih → kartu + dompet ditebak', (tester) async {
    final l = FakeNotifListener();
    final c = await pumpAutoCapture(tester, listener: l);
    await tapVisible(tester, find.widgetWithText(BrutalDashedButton, 'Pilih aplikasi'));
    expect(find.byType(AppPickerScreen), findsOneWidget);
    expect(find.text('SeaBank'), findsOneWidget);
    expect(l.iconRequests, containsAll(['id.dana', 'com.bca.mybca.omni.android']));
    await tester.enterText(find.byType(TextField), 'bca');
    await tester.pumpAndSettle();
    expect(find.text('SeaBank'), findsNothing);
    await tester.tap(find.text('myBCA'));
    await tester.pumpAndSettle();
    expect(find.byType(AppPickerScreen), findsNothing);
    expect(await walletOf(c, 'com.bca.mybca.omni.android'), 'BCA');
    expect(find.byType(SourceCard), findsOneWidget);
    expect(find.text('Masuk ke dompet BCA'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Sudah dipilih → ditandai di daftar.
    await tapVisible(tester, find.widgetWithText(BrutalDashedButton, 'Pilih aplikasi'));
    expect(find.text('DIPILIH'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Kembali'));
    await tester.pumpAndSettle();
  });

  // Q3-3: ketuk app yang sudah DIPILIH cukup menutup picker, pemetaan dompet
  // & sakelar pilihan user tidak ditimpa.
  testWidgets('ketuk aplikasi DIPILIH → picker tertutup tanpa menimpa sumber', (tester) async {
    final c = await pumpAutoCapture(tester, seed: (c) async {
      final repo = c.read(notifRepositoryProvider);
      // Seed bawaan: 1 Cash, 2 BCA, 3 GoPay, 4 Dana. Tebakan nama = BCA.
      await repo.upsertSource(packageName: 'com.bca.mybca.omni.android', appLabel: 'myBCA', walletId: 3);
      await repo.setSourceEnabled('com.bca.mybca.omni.android', false);
    });
    await tapVisible(tester, find.widgetWithText(BrutalDashedButton, 'Pilih aplikasi'));
    expect(find.text('DIPILIH'), findsOneWidget);
    await tester.tap(find.text('myBCA'));
    await tester.pumpAndSettle();
    expect(find.byType(AppPickerScreen), findsNothing);
    expect(await walletOf(c, 'com.bca.mybca.omni.android'), 'GoPay');
    expect(await c.read(notifRepositoryProvider).enabledPackages(), isEmpty);
    expect(find.text('myBCA ditambah.'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('atur sumber: ganti dompet, nonaktif, hapus + Urungkan', (tester) async {
    final c = await pumpAutoCapture(tester, seed: (c) async {
      await c.read(notifRepositoryProvider).upsertSource(packageName: 'id.dana', appLabel: 'DANA');
    });
    expect(find.text('Belum dipetakan ke dompet'), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel(RegExp(r'^DANA, ')));
    await tester.tap(inSheet(find.widgetWithText(BrutalChip, 'GoPay')));
    await tester.pumpAndSettle();
    expect(await walletOf(c, 'id.dana'), 'GoPay');
    expect(find.text('Masuk ke dompet GoPay'), findsOneWidget);

    await tester.tap(toggleOf('Baca notifikasi DANA'));
    await tester.pumpAndSettle();
    expect(await c.read(notifRepositoryProvider).enabledPackages(), isEmpty);

    await tapVisible(tester, find.bySemanticsLabel(RegExp(r'^DANA, ')));
    await tester.tap(inSheet(find.widgetWithText(BrutalButton, 'Hapus dari daftar')));
    await tester.pumpAndSettle();
    expect(find.byType(SourceCard), findsNothing);
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.byType(SourceCard), findsOneWidget);
    expect(await walletOf(c, 'id.dana'), 'GoPay');
  });

  testWidgets('rekam: sakelar, jumlah, hapus dengan konfirmasi', (tester) async {
    final c = await pumpAutoCapture(tester);
    expect(find.text('Belum ada rekaman'), findsOneWidget);
    expect(tester.widget<BrutalButton>(find.widgetWithText(BrutalButton, 'Hapus rekaman')).onPressed, isNull);
    await tapVisible(tester, toggleOf('Rekam notifikasi'));
    expect(await c.read(settingsRepositoryProvider).getBool(SettingKeys.notifRecordEnabled), isTrue);

    await addRecords(c, 2);
    await tester.pumpAndSettle();
    expect(find.text('2 rekaman'), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(BrutalButton, 'Hapus rekaman'));
    expect(find.text('Hapus semua rekaman?'), findsOneWidget);
    await tester.tap(find.widgetWithText(BrutalButton, 'Ya, hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada rekaman'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('target sentuh & tanpa tombol bersarang', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpAutoCapture(tester, seed: (c) async {
      await c.read(notifRepositoryProvider).upsertSource(packageName: 'id.dana', appLabel: 'DANA');
    });
    expectMinTouch(tester, find.byType(BrutalToggle).first);
    expectNoNestedButtons(tester);
    semantics.dispose();
  });
}
