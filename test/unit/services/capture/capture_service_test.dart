// CaptureService & CaptureRunner (PRD §7.2): clipboard sekali per teks,
// draft bersumber kClipboardSource / kShareSource tanpa perlu terdaftar,
// teks non-transaksi tidak membuat draft, share teks & gambar (OCR palsu),
// dan tidak jalan selama app terkunci.
import 'dart:async';
import 'dart:io';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/capture/capture_platform.dart';
import 'package:dompetku/services/capture/capture_runner.dart';
import 'package:dompetku/services/capture/capture_service.dart';
import 'package:dompetku/services/capture/image_text_reader.dart';
import 'package:dompetku/services/temp_files.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter_test/flutter_test.dart';

import '../../repositories/test_db.dart';

class FakeCapturePlatform implements CapturePlatform {
  String? clip;
  int? stamp;
  bool sensitive = false;
  int reads = 0;
  final shares = <SharedItem>[];
  final events = StreamController<void>.broadcast();

  /// Salin teks baru (timestamp ikut berubah seperti Android 8+).
  void copy(String text, {int? at}) {
    clip = text;
    stamp = at ?? (stamp ?? 0) + 1;
  }

  @override
  Future<ClipboardPeek?> peekClipboard() async =>
      ClipboardPeek(hasText: clip != null, stamp: stamp, sensitive: sensitive);

  @override
  Future<String?> readClipboardText() async {
    reads++;
    return clip;
  }

  @override
  Future<List<SharedItem>> takeShares() async {
    final list = List.of(shares);
    shares.clear();
    return list;
  }

  @override
  Stream<void> get onShare => events.stream;
}

class FakeOcr implements ImageTextReader {
  FakeOcr(this.text);
  String? text;
  final read = <String>[];

  @override
  Future<String?> readText(String path) async {
    read.add(path);
    return text;
  }
}

class FakeLock extends ChangeNotifier {
  bool locked = true;
  void set(bool v) {
    locked = v;
    notifyListeners();
  }
}

void main() {
  late AppDatabase db;
  late NotifRepository notifs;
  late SettingsRepository settings;
  late FakeCapturePlatform platform;
  late FakeOcr ocr;
  late Directory tmp;
  late DefaultCaptureService service;
  final now = DateTime(2026, 12, 11, 10, 0);

  setUp(() async {
    db = newTestDb();
    notifs = NotifRepository(db);
    settings = SettingsRepository(db);
    platform = FakeCapturePlatform();
    ocr = FakeOcr(null);
    tmp = await Directory.systemTemp.createTemp('capture_test');
    service = DefaultCaptureService(
      platform: platform,
      ocr: ocr,
      notifs: notifs,
      settings: settings,
      tempFiles: TempFiles(tempDir: () async => tmp, documentsDir: () async => tmp),
      now: () => now,
    );
  });

  tearDown(() async {
    service.dispose();
    await db.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<List<NotifDraft>> drafts() => db.select(db.notifDrafts).get();

  group('clipboard', () {
    test('teks transaksi → draft kClipboardSource tanpa sumber terdaftar, dompet kosong', () async {
      final emitted = <int>[];
      final sub = service.newDrafts.listen(emitted.add);
      platform.copy('Transfer Rp50.000 ke Budi berhasil');

      final id = await service.checkClipboard();
      await Future<void>.delayed(Duration.zero);

      expect(id, isNotNull);
      expect(emitted, [id]);
      final d = (await drafts()).single;
      expect(d.packageName, kClipboardSource);
      expect(d.type, TxType.expense);
      expect(d.amount, 50000);
      expect(d.counterparty, 'Budi');
      expect(d.walletId, isNull);
      expect(d.status, NotifDraftStatus.pending);
      // Sumber semu tidak masuk daftar aplikasi Catat otomatis.
      expect(await db.select(db.notifSources).get(), isEmpty);
      await sub.cancel();
    });

    test('sekali per teks: teks sama (walau draft diabaikan) tidak diproses lagi', () async {
      platform.copy('Pembayaran QRIS Rp25.000 di WARUNG BU SRI berhasil');
      final id = await service.checkClipboard();
      await notifs.dismissDraft(id!);

      // Timestamp beda (disalin ulang) tapi isi sama → tetap dilewati.
      platform.copy('Pembayaran QRIS Rp25.000 di WARUNG BU SRI berhasil');
      expect(await service.checkClipboard(), isNull);
      expect(await drafts(), hasLength(1));
      expect(await settings.getString(SettingKeys.captureClipHash), isNotNull);
    });

    test('timestamp sama → isi clipboard tidak dibaca lagi', () async {
      platform.copy('Teks biasa aja', at: 77);
      await service.checkClipboard();
      expect(platform.reads, 1);
      await service.checkClipboard();
      await service.checkClipboard();
      expect(platform.reads, 1);
      expect(await settings.getString(SettingKeys.captureClipStamp), '77');
    });

    test('teks non-transaksi (OTP, promo, teks biasa) tidak membuat draft', () async {
      for (final t in [
        'Kode OTP kamu 123456 untuk transaksi Rp50.000. Jangan berikan ke siapa pun.',
        'Dapatkan cashback hingga Rp50.000 untuk pembayaran pakai QRIS!',
        'Nanti malam jadi makan?',
      ]) {
        platform.copy(t);
        expect(await service.checkClipboard(), isNull, reason: t);
      }
      expect(await drafts(), isEmpty);
    });

    test('clipboard sensitif (Android 13+) tidak dibaca', () async {
      platform.copy('Transfer Rp50.000 ke Budi berhasil');
      platform.sensitive = true;
      expect(await service.checkClipboard(), isNull);
      expect(platform.reads, 0);
      expect(await drafts(), isEmpty);
    });

    test('clipboard kosong → null tanpa baca', () async {
      expect(await service.checkClipboard(), isNull);
      expect(platform.reads, 0);
    });

    test('Hapus semua data ikut membersihkan state clipboard', () async {
      platform.copy('Transfer Rp50.000 ke Budi berhasil');
      await service.checkClipboard();
      await db.resetAllData();
      expect(await settings.getString(SettingKeys.captureClipHash), isNull);
      expect(await settings.getString(SettingKeys.captureClipStamp), isNull);
    });
  });

  group('share', () {
    test('teks transaksi → draft kShareSource', () async {
      final id = await service.handleSharedText('Kamu baru menerima transfer dana senilai Rp150.000 dari GOOGLE IRELAND LTD');
      final d = (await drafts()).single;
      expect(d.id, id);
      expect(d.packageName, kShareSource);
      expect(d.type, TxType.income);
      expect(d.amount, 150000);
      expect(d.walletId, isNull);
    });

    test('teks bukan transaksi → tanpa draft + pesan "nggak nemu"', () async {
      final msgs = <String>[];
      final sub = service.messages.listen(msgs.add);
      expect(await service.handleSharedText('Halo, apa kabar?'), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(msgs, [kCaptureNotFoundMessage]);
      expect(await drafts(), isEmpty);
      await sub.cancel();
    });

    test('teks sama dibagikan dua kali → satu draft + pesan duplikat', () async {
      final msgs = <String>[];
      final sub = service.messages.listen(msgs.add);
      await service.handleSharedText('Transfer Rp50.000 ke Budi berhasil');
      expect(await service.handleSharedText('Transfer Rp50.000 ke Budi berhasil'), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(await drafts(), hasLength(1));
      expect(msgs, [kCaptureDuplicateMessage]);
      await sub.cancel();
    });

    test('gambar struk → OCR → draft pengeluaran, file dihapus', () async {
      final img = File('${tmp.path}/dompetku_share_1.jpg')..writeAsBytesSync([1, 2, 3]);
      ocr.text = 'INDOMARET\nJl. Melati 1\nAQUA 600ML  4.000\nTOTAL  27.500\nTUNAI  50.000\nKEMBALI  22.500';
      final id = await service.handleSharedImage(img.path);
      expect(id, isNotNull);
      expect(ocr.read, [img.path]);
      expect(img.existsSync(), isFalse);
      final d = (await drafts()).single;
      expect(d.packageName, kShareSource);
      expect(d.type, TxType.expense);
      expect(d.amount, 27500);
    });

    test('screenshot bukti transfer → dibaca sebagai pesan transaksi', () async {
      final img = File('${tmp.path}/dompetku_share_2.png')..writeAsBytesSync([1]);
      ocr.text = 'Transfer Berhasil\nTransfer Rp 75.000 ke SARI WULANDARI\n11 Des 2026 10:00';
      await service.handleSharedImage(img.path);
      final d = (await drafts()).single;
      expect(d.amount, 75000);
      expect(d.counterparty, 'SARI WULANDARI');
    });

    test('gambar tanpa transaksi / gagal → tanpa draft, pesan, file tetap dihapus', () async {
      final msgs = <String>[];
      final sub = service.messages.listen(msgs.add);
      final a = File('${tmp.path}/dompetku_share_3.jpg')..writeAsBytesSync([1]);
      ocr.text = 'Foto kucing lucu';
      expect(await service.handleSharedImage(a.path), isNull);
      final b = File('${tmp.path}/dompetku_share_4.jpg')..writeAsBytesSync([1]);
      ocr.text = 'Transfer GAGAL\nTOTAL Rp 50.000';
      expect(await service.handleSharedImage(b.path), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(a.existsSync() || b.existsSync(), isFalse);
      expect(msgs, [kCaptureNotFoundMessage, kCaptureNotFoundMessage]);
      expect(await drafts(), isEmpty);
      await sub.cancel();
    });

    test('item error dari native → pesan gagal', () async {
      final msgs = <String>[];
      final sub = service.messages.listen(msgs.add);
      await service.processShares(const [SharedItem.error()]);
      await Future<void>.delayed(Duration.zero);
      expect(msgs, [kCaptureFailedMessage]);
      await sub.cancel();
    });
  });

  group('runner', () {
    late FakeLock lock;
    late CaptureRunner runner;
    late TempFiles files;

    setUp(() {
      lock = FakeLock();
      files = TempFiles(tempDir: () async => tmp, documentsDir: () async => tmp);
      runner = CaptureRunner(
        service: service,
        platform: platform,
        tempFiles: files,
        isLocked: () => lock.locked,
        lockChanges: lock,
      );
    });

    tearDown(() => runner.dispose());

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      // Beri waktu operasi DB selesai.
      await db.select(db.notifDrafts).get();
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('terkunci → tidak cek clipboard; setelah buka kunci → draft', () async {
      platform.copy('Transfer Rp50.000 ke Budi berhasil');
      runner.start();
      await runner.sharesClaimed;
      await settle();
      expect(platform.reads, 0);
      expect(await drafts(), isEmpty);

      lock.set(false);
      await settle();
      expect((await drafts()).single.packageName, kClipboardSource);
    });

    test('share cold start: gambar ditahan dari sapuan sampai buka kunci', () async {
      final img = File('${tmp.path}/dompetku_share_9.jpg')..writeAsBytesSync([1]);
      final other = File('${tmp.path}/dompetku_export.csv')..writeAsStringSync('x');
      platform.shares.add(SharedItem.image(img.path));
      ocr.text = 'TOTAL Rp 12.000';
      runner.start();
      await runner.sharesClaimed;
      await files.sweep();
      expect(img.existsSync(), isTrue);
      expect(other.existsSync(), isFalse);
      expect(runner.pendingShares, hasLength(1));

      lock.set(false);
      await settle();
      expect(img.existsSync(), isFalse);
      expect((await drafts()).single.packageName, kShareSource);
    });

    test('iOS (autoClipboard false): clipboard tidak dicek otomatis, Share tetap jalan', () async {
      final ios = CaptureRunner(
        service: service,
        platform: platform,
        tempFiles: files,
        isLocked: () => lock.locked,
        lockChanges: lock,
        autoClipboard: false,
      );
      addTearDown(ios.dispose);
      platform.copy('Transfer Rp50.000 ke Budi berhasil');
      platform.shares.add(const SharedItem.text('Pembelian Rp 30.000 di TOKO ABC berhasil'));
      ios.start();
      lock.set(false);
      await settle();
      ios.onResumed();
      await settle();
      expect(platform.reads, 0);
      expect((await drafts()).single.packageName, kShareSource);
    });

    test('clearAll (Hapus semua data): antrean native & tertunda dibuang beserta gambarnya', () async {
      final held = File('${tmp.path}/dompetku_share_20.jpg')..writeAsBytesSync([1]);
      final queued = File('${tmp.path}/dompetku_share_21.jpg')..writeAsBytesSync([1]);
      platform.shares.add(SharedItem.image(held.path));
      runner.start(); // terkunci → menunggu
      await runner.sharesClaimed;
      expect(runner.pendingShares, hasLength(1));
      platform.shares.add(SharedItem.image(queued.path));

      await runner.clearAll();
      expect(runner.pendingShares, isEmpty);
      expect(platform.shares, isEmpty);
      expect(held.existsSync() || queued.existsSync(), isFalse);

      // Tahanan lepas: file dengan nama sama yang tersisa ikut tersapu.
      File('${tmp.path}/dompetku_share_20.jpg').writeAsBytesSync([1]);
      expect(await files.sweep(), 1);
      lock.set(false);
      await settle();
      expect(await drafts(), isEmpty);
    });

    test('rememberClipboard: clipboard lama tidak ditawarkan setelah Hapus semua data', () async {
      platform.copy('Transfer Rp50.000 ke Budi berhasil', at: 500);
      await runner.rememberClipboard();
      expect(platform.reads, 0, reason: 'cukup timestamp, isi tidak dibaca');
      expect(await settings.getString(SettingKeys.captureClipStamp), '500');
      runner.start();
      lock.set(false);
      await settle();
      expect(await drafts(), isEmpty);

      // Tanpa timestamp (Android < 8): hash isi dicatat.
      platform
        ..clip = 'Pembayaran Rp10.000 berhasil'
        ..stamp = null;
      await runner.rememberClipboard();
      expect(await service.checkClipboard(), isNull);
      expect(await drafts(), isEmpty);
    });

    test('share saat app jalan (ping) diproses kalau tidak terkunci', () async {
      lock.set(false);
      runner.start();
      await settle();
      platform.shares.add(const SharedItem.text('Pembelian Rp 30.000 di TOKO ABC berhasil'));
      platform.events.add(null);
      await settle();
      final d = (await drafts()).single;
      expect(d.packageName, kShareSource);
      expect(d.amount, 30000);
    });
  });
}
