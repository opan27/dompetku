// Layar Export (T-35 UI): rentang (bulan ini / bulan lalu / pilih tanggal),
// jumlah transaksi, rentang kosong → tombol nonaktif, pemetaan ExportRow,
// pilihan format, gagal → snackbar. Juga layout HP kecil & besar.
import 'dart:io';

import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/export/export_controller.dart';
import 'package:dompetku/features/export/export_screen.dart';
import 'package:dompetku/services/export/export_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

class FakeExportService implements ExportService {
  final calls = <(String, ExportRequest)>[];
  bool fail = false;
  ShareOutcome outcome = ShareOutcome.shared;
  int shares = 0;

  Future<File> _make(String fmt, ExportRequest req) async {
    if (fail) throw Exception('disk penuh');
    calls.add((fmt, req));
    return File('dompetku.$fmt');
  }

  @override
  Future<File> toCsv(ExportRequest req) => _make('csv', req);

  @override
  Future<File> toExcel(ExportRequest req) => _make('xlsx', req);

  @override
  Future<File> toPdf(ExportRequest req) => _make('pdf', req);

  @override
  Future<ShareOutcome> share(File file) async {
    shares++;
    return outcome;
  }
}

/// Des: keluar Makan 25rb (AUTO, BCA), masuk Gaji 5jt, transfer BCA→GoPay
/// 100rb. Nov: keluar 10rb.
Future<void> _seed(ProviderContainer c) async {
  final tx = c.read(transactionRepositoryProvider);
  await tx.add(
      type: TxType.expense, amount: 25000, walletId: 2, categoryId: 1, note: 'Warteg', date: DateTime(2026, 12, 2, 12),
      source: TxSource.auto);
  await tx.add(type: TxType.income, amount: 5000000, walletId: 2, categoryId: 7, date: DateTime(2026, 12, 1, 9));
  await tx.transfer(amount: 100000, fromWalletId: 2, toWalletId: 3, date: DateTime(2026, 12, 3, 9));
  await tx.add(type: TxType.expense, amount: 10000, walletId: 1, categoryId: 2, date: DateTime(2026, 11, 20, 9));
}

Future<ProviderContainer> _pumpExport(WidgetTester tester, FakeExportService svc, {bool seed = true}) async {
  final c = await pumpApp(tester, const ExportScreen(), overrides: [exportServiceProvider.overrideWithValue(svc)]);
  if (seed) await _seed(c);
  await tester.pumpAndSettle();
  return c;
}

BrutalButton _button(WidgetTester tester) => tester.widget<BrutalButton>(find.byKey(const Key('export-button')));

void main() {
  testWidgets('bulan ini → 3 transaksi; bulan lalu → 1', (tester) async {
    await _pumpExport(tester, FakeExportService());
    expect(find.text('1 Des 2026 – 31 Des 2026'), findsOneWidget);
    expect(find.text('3 transaksi siap di-export'), findsOneWidget);
    expect(_button(tester).onPressed, isNotNull);
    await tester.tap(find.widgetWithText(BrutalChip, 'Bulan lalu'));
    await tester.pumpAndSettle();
    expect(find.text('1 Nov 2026 – 30 Nov 2026'), findsOneWidget);
    expect(find.text('1 transaksi siap di-export'), findsOneWidget);
  });

  testWidgets('rentang kosong → tombol nonaktif + teks santai', (tester) async {
    await _pumpExport(tester, FakeExportService(), seed: false);
    expect(find.textContaining('Belum ada transaksi di rentang ini'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
  });

  testWidgets('pilih tanggal: picker terbuka; rentang sendiri dihitung', (tester) async {
    final c = await _pumpExport(tester, FakeExportService());
    await tester.tap(find.widgetWithText(BrutalChip, 'Pilih tanggal'));
    await tester.pumpAndSettle();
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    Navigator.of(tester.element(find.byType(DateRangePickerDialog))).pop();
    await tester.pumpAndSettle();
    c.read(exportControllerProvider.notifier).setRange(DateTime(2026, 12, 2), DateTime(2026, 12, 3));
    await tester.pumpAndSettle();
    expect(find.text('2 Des 2026 – 3 Des 2026'), findsOneWidget);
    expect(find.text('2 transaksi siap di-export'), findsOneWidget);
  });

  testWidgets('export CSV: baris lama → baru, jenis/kategori/dompet/sumber benar', (tester) async {
    final svc = FakeExportService();
    await _pumpExport(tester, svc);
    await tester.tap(find.byKey(const Key('export-button')));
    await tester.pumpAndSettle();
    final (fmt, req) = svc.calls.single;
    expect(fmt, 'csv');
    expect(svc.shares, 1);
    expect(req.from, DateTime(2026, 12, 1));
    expect(req.to, DateTime(2026, 12, 31));
    expect(req.rows.map((r) => r.type), ['Masuk', 'Keluar', 'Transfer']);
    final out = req.rows[1];
    expect((out.category, out.wallet, out.amount, out.note, out.source), ('Makan', 'BCA', 25000, 'Warteg', 'AUTO'));
    final tf = req.rows[2];
    expect((tf.category, tf.wallet, tf.toWallet, tf.source), ('', 'BCA', 'GoPay', 'manual'));
    expect(req.rows[0].toWallet, isNull);
    expect(find.text('File export siap! 3 transaksi.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('format Excel & PDF memanggil builder yang sesuai', (tester) async {
    final svc = FakeExportService();
    await _pumpExport(tester, svc);
    for (final (label, fmt) in const [('Excel', 'xlsx'), ('PDF', 'pdf')]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('export-button')));
      await tester.pumpAndSettle();
      expect(svc.calls.last.$1, fmt);
      await tester.pump(const Duration(seconds: 3));
    }
  });

  testWidgets('gagal → snackbar; share ditutup → tanpa snackbar', (tester) async {
    final svc = FakeExportService()..fail = true;
    await _pumpExport(tester, svc);
    await tester.tap(find.byKey(const Key('export-button')));
    await tester.pumpAndSettle();
    expect(find.text('Waduh, export-nya gagal. Coba lagi ya.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    svc
      ..fail = false
      ..outcome = ShareOutcome.dismissed;
    await tester.tap(find.byKey(const Key('export-button')));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  for (final size in const [Size(360, 640), Size(412, 915)]) {
    testWidgets('layout ${size.width.toInt()}×${size.height.toInt()}: tombol export terlihat, tanpa overflow',
        (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await pumpRouterApp(tester,
          initialLocation: AppRoutes.export,
          size: size,
          overrides: [exportServiceProvider.overrideWithValue(FakeExportService())]);
      await _seed(c);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BrutalScreenHeader)).top, greaterThanOrEqualTo(24));
      final btn = tester.getRect(find.byKey(const Key('export-button')));
      expect(btn.bottom + AppShadow.lPlus, lessThanOrEqualTo(size.height - 48));
      final list = find.byType(Scrollable).first;
      final st = tester.state<ScrollableState>(list);
      st.position.jumpTo(st.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text(exportFormatHint(ExportFormat.csv))).bottom,
          lessThanOrEqualTo(tester.getRect(list).bottom));
      expect(tester.takeException(), isNull);
    });
  }
}
