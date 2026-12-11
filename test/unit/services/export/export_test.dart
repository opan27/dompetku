import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dompetku/services/export/export_builders.dart';
import 'package:dompetku/services/export/export_service.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

final req = ExportRequest(
  from: DateTime(2026, 12, 1),
  to: DateTime(2026, 12, 31),
  rows: [
    ExportRow(
        date: DateTime(2026, 12, 5, 12, 30),
        type: ExportType.expense,
        category: 'Makan',
        wallet: 'Tunai',
        amount: 25000,
        note: 'Kopi, "susu"\nbesar'),
    ExportRow(
        date: DateTime(2026, 12, 1, 8, 5),
        type: ExportType.income,
        category: 'Gaji',
        wallet: 'BCA',
        amount: 8000000,
        note: 'PT Maju',
        source: 'AUTO'),
    ExportRow(
        date: DateTime(2026, 12, 6, 19),
        type: ExportType.expense,
        category: 'Makan',
        wallet: 'SPayLater',
        amount: 89000,
        note: '=HYPERLINK("x")',
        source: 'OCR'),
    ExportRow(
        date: DateTime(2026, 12, 7),
        type: ExportType.transfer,
        category: '',
        wallet: 'BCA',
        toWallet: 'SPayLater',
        amount: 89000),
    ExportRow(
        date: DateTime(2026, 12, 8),
        type: ExportType.expense,
        category: 'Transport',
        wallet: 'Tunai',
        amount: 15000),
  ],
);

ByteData font(String name) => ByteData.sublistView(File('assets/fonts/$name').readAsBytesSync());

void main() {
  group('label & nama file', () {
    test('nama file', () {
      expect(exportFileName(req, 'csv'), 'dompetku_2026-12-01_2026-12-31.csv');
      expect(exportFileName(req, 'xlsx'), 'dompetku_2026-12-01_2026-12-31.xlsx');
    });

    test('judul laporan', () {
      expect(reportTitle(req), 'Dompetku — Laporan 1 Des – 31 Des 2026');
      expect(rangeLabel(DateTime(2026, 12, 15), DateTime(2027, 1, 14)), '15 Des 2026 – 14 Jan 2027');
    });

    test('mime', () {
      expect(exportMimeType('a.csv'), 'text/csv');
      expect(exportMimeType('a.pdf'), 'application/pdf');
      expect(exportMimeType('a.xlsx'), contains('spreadsheetml'));
    });
  });

  group('ringkasan kategori', () {
    test('per kategori, transfer tidak dihitung, urut keluar terbesar', () {
      expect(categorySummary(req.rows), const [
        CategorySummary('Makan', expense: 114000, income: 0),
        CategorySummary('Transport', expense: 15000, income: 0),
        CategorySummary('Gaji', expense: 0, income: 8000000),
      ]);
      expect(totals(req.rows), (129000, 8000000));
    });

    test('kosong', () {
      expect(categorySummary(const []), isEmpty);
    });
  });

  group('CSV', () {
    test('escape sel', () {
      expect(csvCell('biasa'), 'biasa');
      expect(csvCell('a,b'), '"a,b"');
      expect(csvCell('kata "kutip"'), '"kata ""kutip"""');
      expect(csvCell('baris\nbaru'), '"baris\nbaru"');
      expect(safeCellText('=1+1'), "'=1+1");
      expect(safeCellText('-5'), "'-5");
      expect(safeCellText('Makan'), 'Makan');
    });

    test('BOM, header, urut tanggal, nominal int, CRLF', () {
      final csv = buildCsv(req);
      expect(csv.startsWith('﻿'), isTrue);
      final lines = csv.substring(1).split('\r\n');
      expect(lines.first, 'Tanggal,Jam,Jenis,Kategori,Dompet,Ke Dompet,Nominal,Catatan,Sumber');
      expect(lines[1], '2026-12-01,08:05,Masuk,Gaji,BCA,,8000000,PT Maju,AUTO');
      expect(lines[2], '2026-12-05,12:30,Keluar,Makan,Tunai,,25000,"Kopi, ""susu""\nbesar",manual');
      expect(lines[3], '2026-12-06,19:00,Keluar,Makan,SPayLater,,89000,"\'=HYPERLINK(""x"")",OCR');
      expect(lines[4], '2026-12-07,00:00,Transfer,,BCA,SPayLater,89000,,manual');
      expect(lines.last, ''); // diakhiri CRLF
      final bytes = buildCsvBytes(req);
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)), csv.substring(1));
    });
  });

  group('Excel', () {
    test('bisa dibaca ulang: sheet Transaksi & Ringkasan', () {
      final xl = Excel.decodeBytes(buildExcel(req));
      expect(xl.tables.keys, containsAll(['Transaksi', 'Ringkasan']));
      expect(xl.tables.keys, isNot(contains('Sheet1')));

      final tx = xl.tables['Transaksi']!;
      expect(tx.maxRows, 6);
      expect(tx.rows[0].map((c) => c?.value.toString()).toList(), exportHeaders);
      final first = tx.rows[1];
      expect(first[0]?.value, isA<DateCellValue>());
      expect((first[0]!.value as DateCellValue).asDateTimeLocal(), DateTime(2026, 12, 1));
      expect(first[2]?.value.toString(), 'Masuk');
      expect(first[6]?.value, const IntCellValue(8000000));

      final sum = xl.tables['Ringkasan']!;
      expect(sum.rows[0][0]?.value.toString(), 'Dompetku — Laporan 1 Des – 31 Des 2026');
      expect(sum.rows[1].map((c) => c?.value.toString()).toList(), ['Kategori', 'Keluar', 'Masuk']);
      expect(sum.rows[2][0]?.value.toString(), 'Makan');
      expect(sum.rows[2][1]?.value, const IntCellValue(114000));
      final total = sum.rows.last;
      expect(total[0]?.value.toString(), 'Total');
      expect(total[1]?.value, const IntCellValue(129000));
      expect(total[2]?.value, const IntCellValue(8000000));
    });
  });

  group('PDF', () {
    test('menghasilkan PDF valid dengan font Lexend', () async {
      final bytes = await buildPdf(req,
          regular: font('Lexend-Medium.ttf'), bold: font('Lexend-SemiBold.ttf'), generatedAt: DateTime(2026, 12, 10));
      expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
      expect(bytes.length, greaterThan(1000));
    });

    test('rentang kosong tetap jadi PDF', () async {
      final bytes = await buildPdf(ExportRequest(from: DateTime(2026, 1, 1), to: DateTime(2026, 1, 31), rows: const []),
          regular: font('Lexend-Medium.ttf'), bold: font('Lexend-SemiBold.ttf'));
      expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });

  group('FileExportService', () {
    late Directory dir;
    late FakeShareGateway share;
    late FileExportService svc;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('dompetku_export_');
      share = FakeShareGateway();
      svc = FileExportService(
        shareGateway: share,
        tempDir: () async => dir,
        loadAsset: (key) async => ByteData.sublistView(File(key).readAsBytesSync()),
        clock: () => DateTime(2026, 12, 10),
      );
    });

    tearDown(() => dir.deleteSync(recursive: true));

    test('tulis 3 format ke folder temporer dengan nama baku', () async {
      final csv = await svc.toCsv(req);
      final xlsx = await svc.toExcel(req);
      final pdf = await svc.toPdf(req);
      expect(csv.path, endsWith('dompetku_2026-12-01_2026-12-31.csv'));
      expect(xlsx.path, endsWith('dompetku_2026-12-01_2026-12-31.xlsx'));
      expect(pdf.path, endsWith('dompetku_2026-12-01_2026-12-31.pdf'));
      for (final f in [csv, xlsx, pdf]) {
        expect(f.parent.path, dir.path);
        expect(f.lengthSync(), greaterThan(0));
      }
    });

    test('share lewat gateway', () async {
      final f = await svc.toCsv(req);
      expect(await svc.share(f), ShareOutcome.shared);
      expect(share.shared, [f.path]);
      // Q3-14: file sementara dihapus setelah share sheet selesai.
      expect(f.existsSync(), isFalse);
    });

    test('share ditutup → file sementara tetap dihapus', () async {
      share.outcome = ShareOutcome.dismissed;
      final f = await svc.toPdf(req);
      expect(await svc.share(f), ShareOutcome.dismissed);
      expect(f.existsSync(), isFalse);
    });
  });
}
