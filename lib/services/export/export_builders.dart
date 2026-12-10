// Pembangun isi file export (fungsi murni: string/bytes) — T-35.
import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/format.dart';
import 'export_models.dart';

const _bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

String _two(int v) => v.toString().padLeft(2, '0');

/// 2026-12-01
String isoDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// 14:05
String clockTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

/// 1 Des 2026
String humanDate(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

/// `dompetku_2026-12-01_2026-12-31.csv`
String exportFileName(ExportRequest req, String ext) => 'dompetku_${isoDate(req.from)}_${isoDate(req.to)}.$ext';

/// "1 Des – 31 Des 2026" (tahun sama) atau "1 Des 2026 – 31 Jan 2027".
String rangeLabel(DateTime from, DateTime to) {
  final a = from.year == to.year ? '${from.day} ${_bulan[from.month - 1]}' : humanDate(from);
  return '$a – ${humanDate(to)}';
}

/// "Dompetku — Laporan 1 Des – 31 Des 2026"
String reportTitle(ExportRequest req) => 'Dompetku — Laporan ${rangeLabel(req.from, req.to)}';

/// Baris diurutkan dari yang terlama (stabil).
List<ExportRow> sortedRows(List<ExportRow> rows) {
  final indexed = rows.indexed.toList()
    ..sort((a, b) {
      final c = a.$2.date.compareTo(b.$2.date);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// Total keluar & masuk per kategori (transfer tidak dihitung). Urut keluar
/// terbesar, lalu masuk terbesar, lalu nama.
List<CategorySummary> categorySummary(List<ExportRow> rows) {
  final exp = <String, int>{};
  final inc = <String, int>{};
  for (final r in rows) {
    final name = r.category.isEmpty ? 'Tanpa kategori' : r.category;
    if (r.type == ExportType.expense) {
      exp[name] = (exp[name] ?? 0) + r.amount;
      inc.putIfAbsent(name, () => 0);
    } else if (r.type == ExportType.income) {
      inc[name] = (inc[name] ?? 0) + r.amount;
      exp.putIfAbsent(name, () => 0);
    }
  }
  final out = [for (final k in exp.keys) CategorySummary(k, expense: exp[k]!, income: inc[k]!)];
  out.sort((a, b) {
    var c = b.expense.compareTo(a.expense);
    if (c != 0) return c;
    c = b.income.compareTo(a.income);
    return c != 0 ? c : a.category.compareTo(b.category);
  });
  return out;
}

/// (total keluar, total masuk) tanpa transfer.
(int, int) totals(List<ExportRow> rows) {
  var e = 0, i = 0;
  for (final r in rows) {
    if (r.type == ExportType.expense) e += r.amount;
    if (r.type == ExportType.income) i += r.amount;
  }
  return (e, i);
}

const exportHeaders = ['Tanggal', 'Jam', 'Jenis', 'Kategori', 'Dompet', 'Ke Dompet', 'Nominal', 'Catatan', 'Sumber'];

/// Teks yang diawali = + - @ dianggap rumus oleh Excel/Sheets ("CSV
/// injection"); catatan bisa berasal dari notifikasi aplikasi lain, jadi
/// diberi awalan kutip tunggal.
String safeCellText(String s) => RegExp(r'^[=+\-@\t\r]').hasMatch(s) ? "'$s" : s;

/// Escape satu sel CSV (RFC 4180): bungkus kutip kalau ada koma/kutip/baris
/// baru, kutip digandakan.
String csvCell(String s) {
  if (s.contains(RegExp(r'[",\r\n]'))) return '"${s.replaceAll('"', '""')}"';
  return s;
}

/// Isi CSV: BOM UTF-8 + header + baris, pemisah koma, akhir baris CRLF.
/// Nominal ditulis sebagai angka bulat tanpa pemisah ribuan.
String buildCsv(ExportRequest req) {
  final b = StringBuffer('﻿');
  b.write(exportHeaders.join(','));
  b.write('\r\n');
  for (final r in sortedRows(req.rows)) {
    final cells = [
      isoDate(r.date),
      clockTime(r.date),
      r.type,
      safeCellText(r.category),
      safeCellText(r.wallet),
      safeCellText(r.toWallet ?? ''),
      r.amount.toString(),
      safeCellText(r.note),
      r.source,
    ];
    b.write(cells.map(csvCell).join(','));
    b.write('\r\n');
  }
  return b.toString();
}

/// CSV sebagai bytes UTF-8 (BOM sudah di dalam string).
Uint8List buildCsvBytes(ExportRequest req) => Uint8List.fromList(utf8.encode(buildCsv(req)));

const excelSheetTransactions = 'Transaksi';
const excelSheetSummary = 'Ringkasan';

/// File .xlsx: sheet "Transaksi" (semua baris) & "Ringkasan" (per kategori).
Uint8List buildExcel(ExportRequest req) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
  excel.rename(defaultSheet, excelSheetTransactions);
  final bold = CellStyle(bold: true);

  final tx = excel[excelSheetTransactions];
  tx.appendRow([for (final h in exportHeaders) TextCellValue(h)]);
  for (final r in sortedRows(req.rows)) {
    tx.appendRow([
      DateCellValue(year: r.date.year, month: r.date.month, day: r.date.day),
      TextCellValue(clockTime(r.date)),
      TextCellValue(r.type),
      TextCellValue(r.category),
      TextCellValue(r.wallet),
      TextCellValue(r.toWallet ?? ''),
      IntCellValue(r.amount),
      TextCellValue(r.note),
      TextCellValue(r.source),
    ]);
  }

  final sum = excel[excelSheetSummary];
  sum.appendRow([TextCellValue(reportTitle(req))]);
  sum.appendRow([TextCellValue('Kategori'), TextCellValue('Keluar'), TextCellValue('Masuk')]);
  for (final s in categorySummary(req.rows)) {
    sum.appendRow([TextCellValue(s.category), IntCellValue(s.expense), IntCellValue(s.income)]);
  }
  final (e, i) = totals(req.rows);
  sum.appendRow([TextCellValue('Total'), IntCellValue(e), IntCellValue(i)]);

  for (var c = 0; c < exportHeaders.length; c++) {
    tx.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle = bold;
  }
  for (var c = 0; c < 3; c++) {
    sum.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 1)).cellStyle = bold;
  }
  sum.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).cellStyle = bold;

  excel.setDefaultSheet(excelSheetTransactions);
  final bytes = excel.encode();
  if (bytes == null) throw StateError('Gagal membuat file Excel.');
  return Uint8List.fromList(bytes);
}

/// File PDF A4: judul, ringkasan total, tabel ringkasan kategori, tabel
/// transaksi. [regular]/[bold] = TTF Lexend (aset lokal, mendukung "Rp", "—").
Future<Uint8List> buildPdf(
  ExportRequest req, {
  required ByteData regular,
  required ByteData bold,
  DateTime? generatedAt,
}) {
  final theme = pw.ThemeData.withFont(base: pw.Font.ttf(regular), bold: pw.Font.ttf(bold));
  final doc = pw.Document(theme: theme, title: reportTitle(req), author: 'Dompetku');
  final rows = sortedRows(req.rows);
  final summary = categorySummary(rows);
  final (e, i) = totals(rows);
  final made = generatedAt ?? DateTime.now();

  const small = pw.TextStyle(fontSize: 8);
  final head = pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
  const headDecoration = pw.BoxDecoration(color: PdfColors.grey300);

  String walletLabel(ExportRow r) => r.toWallet == null || r.toWallet!.isEmpty ? r.wallet : '${r.wallet} ke ${r.toWallet}';

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    footer: (ctx) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text('Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}', style: small),
    ),
    build: (ctx) => [
      pw.Text(reportTitle(req), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text('Dibuat ${humanDate(made)} · ${rows.length} transaksi', style: small),
      pw.SizedBox(height: 12),
      pw.Text('Masuk: ${rupiah(i)}    Keluar: ${rupiah(e)}    Selisih: ${rupiah(i - e, sign: true)}',
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 16),
      pw.Text('Ringkasan per kategori', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      pw.TableHelper.fromTextArray(
        headers: const ['Kategori', 'Keluar', 'Masuk'],
        data: [
          for (final s in summary) [s.category, rupiah(s.expense), rupiah(s.income)],
          ['Total', rupiah(e), rupiah(i)],
        ],
        headerStyle: head,
        cellStyle: small,
        headerDecoration: headDecoration,
        cellAlignments: const {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight},
        headerAlignments: const {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight},
      ),
      pw.SizedBox(height: 16),
      pw.Text('Transaksi', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      if (rows.isEmpty)
        pw.Text('Belum ada transaksi di rentang ini.', style: small)
      else
        pw.TableHelper.fromTextArray(
          headers: const ['Tanggal', 'Jenis', 'Kategori', 'Dompet', 'Catatan', 'Nominal'],
          data: [
            for (final r in rows)
              [
                '${r.date.day} ${_bulan[r.date.month - 1]} ${clockTime(r.date)}',
                r.type,
                r.category,
                walletLabel(r),
                r.note,
                rupiah(r.amount),
              ],
          ],
          headerStyle: head,
          cellStyle: small,
          headerDecoration: headDecoration,
          columnWidths: const {
            0: pw.FlexColumnWidth(1.3),
            1: pw.FlexColumnWidth(0.9),
            2: pw.FlexColumnWidth(1.3),
            3: pw.FlexColumnWidth(1.5),
            4: pw.FlexColumnWidth(2.2),
            5: pw.FlexColumnWidth(1.3),
          },
          cellAlignments: const {5: pw.Alignment.centerRight},
          headerAlignments: const {5: pw.Alignment.centerRight},
        ),
    ],
  ));
  return doc.save();
}
