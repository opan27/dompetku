// Kartu "Catat transaksi ini?" di HP kecil & besar (teks sistem 1.15,
// status bar & gesture bar): tanpa overflow, isi di dalam kartu, tombol
// ≥ 44 dan terlihat di atas gesture bar.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/capture/widgets/capture_prompt.dart';
import 'package:dompetku/features/home/widgets/notif_draft_card.dart';
import 'package:dompetku/services/capture/capture_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'capture_test_utils.dart';

const _top = 24.0, _gesture = 48.0;

void main() {
  for (final size in const [Size(360, 640), Size(412, 915)]) {
    final name = '${size.width.toInt()}×${size.height.toInt()}';

    testWidgets('$name kartu Catat transaksi ini?: muat & tombol terlihat', (tester) async {
      tester.view.padding = const FakeViewPadding(top: _top, bottom: _gesture);
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final capture = FakeCaptureService();
      final c = await pumpRouterApp(tester,
          initialLocation: AppRoutes.home, size: size, overrides: [captureServiceProvider.overrideWithValue(capture)]);
      final id = await insertCaptureDraft(c,
          amount: 99999999999, counterparty: 'PT NAMA TOKO YANG PANJANG SEKALI SAMPAI DUA BARIS INDONESIA');
      capture.emit(id);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final sheet = find.byType(CapturePromptSheet);
      expect(sheet, findsOneWidget);
      expect(tester.getRect(find.byType(BrutalSheet)).top, greaterThanOrEqualTo(_top));
      final scroll = find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
      final state = tester.state<ScrollableState>(scroll);
      state.position.jumpTo(state.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final card = tester.getRect(find.descendant(of: sheet, matching: find.byType(NotifDraftCard)));
      for (final l in ['Simpan', 'Ubah', 'Abaikan']) {
        final b = find.descendant(of: sheet, matching: find.widgetWithText(BrutalButton, l));
        expectMinTouch(tester, b);
        final r = tester.getRect(b);
        expect(r.left, greaterThanOrEqualTo(card.left), reason: l);
        expect(r.right, lessThanOrEqualTo(card.right), reason: l);
        expect(r.bottom + AppShadow.m, lessThanOrEqualTo(size.height - _gesture), reason: l);
      }
      // Chip dompet membungkus di dalam kartu.
      final chips = find.descendant(of: sheet, matching: find.byType(BrutalChip));
      expect(chips, findsWidgets);
      for (var i = 0; i < chips.evaluate().length; i++) {
        expect(tester.getRect(chips.at(i)).right, lessThanOrEqualTo(card.right));
      }
    });
  }
}
