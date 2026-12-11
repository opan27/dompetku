// Catat dari clipboard & Share Sheet (PRD §7.2) — pengganti catat otomatis
// di flavor lite (juga aktif di full). Hasilnya draft di antrean yang sama
// dengan notifikasi (§7.1): sumber semu [kClipboardSource] / [kShareSource],
// dompet kosong (dipilih user saat konfirmasi), anti-dobel repository tetap
// berlaku. Tidak ada jaringan: OCR gambar on-device (ML Kit).
import 'dart:async';
import 'dart:convert' show utf8;

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../ocr/receipt_parser.dart' show parseReceiptText;
import '../temp_files.dart';
import 'capture_platform.dart';
import 'image_text_reader.dart';
import 'text_capture.dart';

export 'capture_platform.dart' show SharedItem, SharedItemType;

/// `packageName` draft dari clipboard.
const kClipboardSource = 'dompetku.clipboard';

/// `packageName` draft dari Share Sheet (teks atau gambar).
const kShareSource = 'dompetku.share';

/// Sumber semu (bukan aplikasi terpasang): jangan tampil di daftar sumber
/// Catat otomatis dan jangan dicari ikonnya.
bool isCaptureSource(String packageName) => packageName == kClipboardSource || packageName == kShareSource;

/// Pesan untuk snackbar saat yang dibagikan bukan transaksi.
const kCaptureNotFoundMessage = 'Dompi nggak nemu transaksi di situ';

/// Pesan saat yang dibagikan sama dengan draft yang sudah ada.
const kCaptureDuplicateMessage = 'Transaksi ini udah ada di daftar konfirmasi';

/// Pesan saat yang dibagikan gagal dibaca (gambar rusak / kebesaran).
const kCaptureFailedMessage = 'Dompi nggak bisa baca yang dibagikan';

/// Judul draft per sumber (tampil sebagai asal draft).
const kClipboardDraftTitle = 'Clipboard';
const kShareDraftTitle = 'Share';

/// Batas teks OCR yang disimpan di draft.
const _maxDraftBody = 1000;

abstract class CaptureService {
  /// Cek clipboard; kalau teks baru & terbaca transaksi → buat draft (sumber
  /// [kClipboardSource]), kembalikan id draft, else null.
  Future<int?> checkClipboard();

  /// id draft baru dari clipboard/share, untuk ditampilkan UI sebagai kartu
  /// "Catat transaksi ini?".
  Stream<int> get newDrafts;
}

/// Pola teks yang membuat hasil OCR struk TIDAK dijadikan draft (OTP, gagal).
/// Promo/diskon sengaja tidak ikut: struk asli sering memuatnya.
final _receiptRejectRe = RegExp(
  r'(?<![\p{L}\p{N}])(?:otp|kode\s+verifikasi|gagal|dibatalkan|ditolak|tidak\s+berhasil|belum\s+berhasil)',
  caseSensitive: false,
  unicode: true,
);

class DefaultCaptureService implements CaptureService {
  DefaultCaptureService({
    required CapturePlatform platform,
    required ImageTextReader ocr,
    required NotifRepository notifs,
    required SettingsRepository settings,
    required TempFiles tempFiles,
    DateTime Function()? now,
  })  : _platform = platform,
        _ocr = ocr,
        _notifs = notifs,
        _settings = settings,
        _files = tempFiles,
        _now = now ?? DateTime.now;

  final CapturePlatform _platform;
  final ImageTextReader _ocr;
  final NotifRepository _notifs;
  final SettingsRepository _settings;
  final TempFiles _files;
  final DateTime Function() _now;

  final _drafts = StreamController<int>.broadcast();
  final _messages = StreamController<String>.broadcast();
  Future<int?>? _clipRunning;
  Future<void> _shareQueue = Future.value();

  @override
  Stream<int> get newDrafts => _drafts.stream;

  /// Pesan untuk snackbar (mis. [kCaptureNotFoundMessage]) setelah Share
  /// yang tidak menghasilkan draft. Clipboard selalu diam.
  Stream<String> get messages => _messages.stream;

  @override
  Future<int?> checkClipboard() => _clipRunning ??= _checkClipboard().whenComplete(() => _clipRunning = null);

  Future<int?> _checkClipboard() async {
    try {
      final peek = await _platform.peekClipboard();
      if (peek == null || !peek.hasText) return null;
      final stamp = peek.stamp?.toString();
      if (stamp != null && await _settings.getString(SettingKeys.captureClipStamp) == stamp) return null;
      if (peek.sensitive) {
        // Password / OTP dari pengelola sandi: jangan dibaca sama sekali.
        if (stamp != null) await _settings.setString(SettingKeys.captureClipStamp, stamp);
        return null;
      }
      final raw = await _platform.readClipboardText();
      // null = ditolak sistem (app belum fokus) → coba lagi lain kali.
      if (raw == null) return null;
      if (stamp != null) await _settings.setString(SettingKeys.captureClipStamp, stamp);
      final text = raw.trim();
      if (text.isEmpty) return null;
      final hash = sha256.convert(utf8.encode(text)).toString();
      // Sekali per teks: yang sudah diproses (termasuk diabaikan) dilewati.
      if (await _settings.getString(SettingKeys.captureClipHash) == hash) return null;
      final parse = parseCaptureText(text);
      final id = parse == null ? null : await _addDraft(kClipboardSource, kClipboardDraftTitle, parse);
      await _settings.setString(SettingKeys.captureClipHash, hash);
      return id;
    } catch (e) {
      debugPrint('Cek clipboard gagal: $e');
      return null;
    }
  }

  /// Catat clipboard saat ini sebagai "sudah dilihat" tanpa membuat draft
  /// (dipanggil setelah "Hapus semua data" supaya teks lama tidak
  /// ditawarkan ke pengguna baru). Android 8+: cukup timestamp (isi tidak
  /// dibaca → tanpa toast); tanpa timestamp: hash isinya. Tidak melempar.
  Future<void> markClipboardSeen() async {
    try {
      final peek = await _platform.peekClipboard();
      if (peek == null || !peek.hasText) return;
      final stamp = peek.stamp;
      if (stamp != null) {
        await _settings.setString(SettingKeys.captureClipStamp, stamp.toString());
        return;
      }
      if (peek.sensitive) return;
      final text = (await _platform.readClipboardText())?.trim();
      if (text == null || text.isEmpty) return;
      await _settings.setString(SettingKeys.captureClipHash, sha256.convert(utf8.encode(text)).toString());
    } catch (e) {
      debugPrint('Tandai clipboard gagal: $e');
    }
  }

  /// Teks dari Share Sheet → draft [kShareSource]. Bukan transaksi → pesan
  /// [kCaptureNotFoundMessage] di [messages].
  Future<int?> handleSharedText(String text) => _serial(() async {
        final parse = parseCaptureText(text);
        if (parse == null) {
          _messages.add(kCaptureNotFoundMessage);
          return null;
        }
        return _addShareDraft(parse);
      });

  /// Gambar dari Share Sheet → OCR on-device → draft [kShareSource]. Teks
  /// dibaca dulu sebagai pesan transaksi (screenshot notifikasi / bukti
  /// transfer), lalu sebagai struk (total = pengeluaran). File gambar
  /// selalu dihapus setelahnya.
  Future<int?> handleSharedImage(String path) => _serial(() async {
        String? text;
        try {
          text = await _ocr.readText(path);
        } catch (e) {
          debugPrint('OCR gambar share gagal: $e');
          _messages.add(kCaptureFailedMessage);
          return null;
        } finally {
          await _files.delete(path);
        }
        final parse = text == null ? null : _parseImageText(text);
        if (parse == null) {
          _messages.add(kCaptureNotFoundMessage);
          return null;
        }
        return _addShareDraft(parse);
      });

  /// Proses item Share berurutan.
  Future<void> processShares(List<SharedItem> items) async {
    for (final item in items) {
      switch (item.type) {
        case SharedItemType.text:
          await handleSharedText(item.text!);
        case SharedItemType.image:
          await handleSharedImage(item.path!);
        case SharedItemType.error:
          _messages.add(kCaptureFailedMessage);
      }
    }
  }

  CaptureParse? _parseImageText(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final asMessage = parseCaptureText(t);
    if (asMessage != null) return _withBody(asMessage, t);
    if (_receiptRejectRe.hasMatch(t)) return null;
    final receipt = parseReceiptText(t);
    final total = receipt.total;
    if (total == null || total <= 0) return null;
    return CaptureParse(type: TxType.expense, amount: total, counterparty: receipt.merchant, text: _clip(t));
  }

  CaptureParse _withBody(CaptureParse p, String text) =>
      CaptureParse(type: p.type, amount: p.amount, counterparty: p.counterparty, text: _clip(text));

  static String _clip(String s) => s.length <= _maxDraftBody ? s : s.substring(0, _maxDraftBody);

  Future<int?> _addShareDraft(CaptureParse parse) async {
    try {
      final id = await _addDraft(kShareSource, kShareDraftTitle, parse);
      if (id == null) _messages.add(kCaptureDuplicateMessage);
      return id;
    } catch (e) {
      debugPrint('Draft share gagal: $e');
      _messages.add(kCaptureFailedMessage);
      return null;
    }
  }

  Future<int?> _addDraft(String source, String title, CaptureParse parse) async {
    final id = await _notifs.addDraft(
      packageName: source,
      title: title,
      body: parse.text,
      postedAt: _now(),
      type: parse.type,
      amount: parse.amount,
      counterparty: parse.counterparty,
      requireSource: false,
    );
    if (id != null) _drafts.add(id);
    return id;
  }

  Future<T> _serial<T>(Future<T> Function() work) {
    final done = Completer<T>();
    _shareQueue = _shareQueue.then((_) async {
      try {
        done.complete(await work());
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    return done.future;
  }

  void dispose() {
    _drafts.close();
    _messages.close();
  }
}

/// Implementasi asli (dipakai runner untuk Share). UI cukup
/// [captureServiceProvider].
final defaultCaptureServiceProvider = Provider<DefaultCaptureService>((ref) {
  final service = DefaultCaptureService(
    platform: ref.watch(capturePlatformProvider),
    ocr: ref.watch(imageTextReaderProvider),
    notifs: ref.watch(notifRepositoryProvider),
    settings: ref.watch(settingsRepositoryProvider),
    tempFiles: ref.watch(tempFilesProvider),
    now: ref.watch(clockProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Override di test dengan service palsu.
final captureServiceProvider = Provider<CaptureService>((ref) => ref.watch(defaultCaptureServiceProvider));

/// Pesan Share yang tidak menghasilkan draft (untuk snackbar), mis.
/// [kCaptureNotFoundMessage]. Dengarkan dengan `ref.listen`.
final captureMessagesProvider = StreamProvider<String>((ref) => ref.watch(defaultCaptureServiceProvider).messages);
