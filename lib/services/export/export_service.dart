// Export transaksi ke CSV / Excel / PDF lalu bagikan via share sheet — T-35.
// Semua file dibuat di HP (folder temporer app); tidak ada jaringan.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../backup_gateways.dart';
import '../temp_files.dart';
import 'export_builders.dart';
import 'export_models.dart';

export '../backup_gateways.dart' show ShareOutcome;
export 'export_models.dart';

abstract interface class ExportService {
  Future<File> toCsv(ExportRequest req);
  Future<File> toExcel(ExportRequest req);
  Future<File> toPdf(ExportRequest req);

  /// Buka share sheet sistem untuk [file] (simpan ke Files/Drive/WA — dipilih
  /// user). Setelah share sheet selesai, [file] (sementara, di cache) dihapus.
  Future<ShareOutcome> share(File file);
}

typedef AssetLoader = Future<ByteData> Function(String key);

const _fontRegular = 'assets/fonts/Lexend-Medium.ttf';
const _fontBold = 'assets/fonts/Lexend-SemiBold.ttf';

class FileExportService implements ExportService {
  FileExportService({
    required ShareGateway shareGateway,
    Future<Directory> Function()? tempDir,
    AssetLoader? loadAsset,
    DateTime Function()? clock,
  })  : _share = shareGateway,
        _tempDir = tempDir ?? getTemporaryDirectory,
        _loadAsset = loadAsset ?? rootBundle.load,
        _clock = clock ?? DateTime.now;

  final ShareGateway _share;
  final Future<Directory> Function() _tempDir;
  final AssetLoader _loadAsset;
  final DateTime Function() _clock;

  Future<File> _write(ExportRequest req, String ext, Uint8List bytes) async {
    final dir = await _tempDir();
    final file = File('${dir.path}${Platform.pathSeparator}${exportFileName(req, ext)}');
    return file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<File> toCsv(ExportRequest req) => _write(req, 'csv', buildCsvBytes(req));

  @override
  Future<File> toExcel(ExportRequest req) => _write(req, 'xlsx', buildExcel(req));

  @override
  Future<File> toPdf(ExportRequest req) async {
    final bytes = await buildPdf(
      req,
      regular: await _loadAsset(_fontRegular),
      bold: await _loadAsset(_fontBold),
      generatedAt: _clock(),
    );
    return _write(req, 'pdf', bytes);
  }

  @override
  Future<ShareOutcome> share(File file) async {
    final name = file.uri.pathSegments.last;
    try {
      return await _share.shareFile(file.path, mimeType: exportMimeType(name), subject: name);
    } finally {
      // Android menyalin file ke cache share_plus sebelum dibagikan, jadi
      // aslinya aman dihapus begitu share sheet selesai.
      await deleteTempQuietly(file.path);
    }
  }
}

/// MIME dari ekstensi nama file export.
String exportMimeType(String fileName) {
  final ext = fileName.split('.').last.toLowerCase();
  return switch (ext) {
    'csv' => 'text/csv',
    'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'pdf' => 'application/pdf',
    'txt' => 'text/plain',
    _ => 'application/octet-stream',
  };
}

/// Override di test dengan service/gateway palsu.
final exportServiceProvider = Provider<ExportService>(
  (ref) => FileExportService(shareGateway: ref.watch(shareGatewayProvider)),
);
