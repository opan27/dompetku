// Layar Catat otomatis, daftar aplikasi, dan sheet sumber di HP kecil &
// besar, teks 1.15, status bar & gesture bar: tanpa overflow, tombol
// terbawah tidak ketutup, ikon aplikasi dimuat malas.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/auto_capture/app_picker_screen.dart';
import 'package:dompetku/services/backup_gateways.dart';
import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'auto_capture_test_utils.dart';

const _top = 24.0, _gesture = 48.0;
const _longLabel = 'Aplikasi Bank Digital Super Panjang Sekali Namanya';

void _systemBars(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
  tester.platformDispatcher.textScaleFactorTestValue = 1.15;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

final _manyApps = [
  for (var i = 0; i < 60; i++) InstalledApp(packageName: 'com.contoh.aplikasi$i.android.panjang', label: '$_longLabel $i'),
];

Future<(ProviderContainer, FakeNotifListener)> _pump(WidgetTester tester, Size size) async {
  _systemBars(tester);
  final l = FakeNotifListener(apps: _manyApps);
  final c = await pumpRouterApp(tester, initialLocation: AppRoutes.autoCapture, size: size, overrides: [
    // Catat otomatis hanya ada di flavor full (lite dialihkan ke Akun).
    appFlavorProvider.overrideWithValue(AppFlavor.full),
    notifListenerServiceProvider.overrideWithValue(l),
    shareGatewayProvider.overrideWithValue(FakeShare()),
  ]);
  final repo = c.read(notifRepositoryProvider);
  for (var i = 0; i < 4; i++) {
    await repo.upsertSource(packageName: _manyApps[i].packageName, appLabel: _manyApps[i].label, walletId: i == 0 ? null : 2);
  }
  await addRecords(c, 3);
  await tester.pumpAndSettle();
  return (c, l);
}

/// Gulir sampai ujung; ulangi karena tinggi list malas baru pasti setelah dibangun.
Future<void> _scrollToEnd(WidgetTester tester, Finder scrollable) async {
  final st = tester.state<ScrollableState>(scrollable);
  for (var i = 0; i < 5; i++) {
    st.position.jumpTo(st.position.maxScrollExtent);
    await tester.pumpAndSettle();
    if (st.position.pixels >= st.position.maxScrollExtent) break;
  }
}

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name layar berisi: tanpa overflow, tombol hapus rekaman tidak ketutup', (tester) async {
      await _pump(tester, size);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(_top));
      expect(tester.getRect(mainScrollable).bottom, lessThanOrEqualTo(size.height - _gesture + 0.5));
      await _scrollToEnd(tester, mainScrollable);
      expect(tester.takeException(), isNull);
      final del = tester.getRect(find.widgetWithText(BrutalButton, 'Hapus rekaman'));
      expect(del.bottom + AppShadow.l, lessThanOrEqualTo(size.height - _gesture));
    });

    testWidgets('$name daftar aplikasi: tanpa overflow, ikon dimuat malas', (tester) async {
      final (_, l) = await _pump(tester, size);
      l.iconRequests.clear();
      await tapVisible(tester, find.widgetWithText(BrutalDashedButton, 'Pilih aplikasi'));
      expect(find.byType(AppPickerScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(l.iconRequests.length, lessThan(_manyApps.length), reason: 'ikon hanya untuk baris yang tampil');
      final list = find.descendant(of: find.byType(AppPickerScreen), matching: find.byType(Scrollable)).last;
      expect(tester.getRect(list).bottom, lessThanOrEqualTo(size.height - _gesture + 0.5));
      await _scrollToEnd(tester, list);
      expect(tester.takeException(), isNull);
      expect(find.text('$_longLabel 59'), findsOneWidget);
      expect(tester.getRect(find.text('$_longLabel 59')).bottom, lessThanOrEqualTo(size.height - _gesture));
    });

    testWidgets('$name sheet sumber: tombol hapus tidak ketutup', (tester) async {
      await _pump(tester, size);
      await tapVisible(tester, find.bySemanticsLabel(RegExp('^$_longLabel 1, ')));
      expect(tester.takeException(), isNull);
      final sheet = find.byType(BrutalSheet);
      expect(tester.getRect(sheet).top, greaterThanOrEqualTo(_top));
      final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
      final st = tester.state<ScrollableState>(scroll);
      st.position.jumpTo(st.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final del = tester.getRect(inSheet(find.widgetWithText(BrutalButton, 'Hapus dari daftar')));
      expect(del.bottom + AppShadow.l, lessThanOrEqualTo(size.height - _gesture));
    });
  }
}
