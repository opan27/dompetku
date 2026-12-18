// "Hapus semua data" (Q3-5): semua langkah dipanggil berurutan (notif →
// pengingat → DB → secure storage → file), satu gagal tidak menghentikan
// yang lain, DB kembali seperti instalasi baru, PIN hilang.
import 'dart:io';
import 'dart:typed_data';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/data_wipe_service.dart';
import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:dompetku/services/ocr/receipt_photo_store.dart';
import 'package:dompetku/services/pin_service.dart';
import 'package:dompetku/services/reminders/reminder_service.dart';
import 'package:dompetku/services/temp_files.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

final _log = <String>[];

class _Notif implements NotifListenerService {
  bool failClear = false;
  @override
  bool get isSupported => true;
  @override
  Future<bool> isPermissionGranted() async => true;
  @override
  Future<void> openPermissionSettings() async {}
  @override
  Future<void> setWatchedPackages(List<String> packages) async => _log.add('notif.watch:${packages.length}');
  @override
  Future<void> setEnabled(bool enabled) async => _log.add('notif.enabled:$enabled');
  @override
  Future<List<RawNotif>> peekQueue() async => const [];
  @override
  Future<void> ackQueue(List<int> ids) async {}
  @override
  Future<void> clearAll() async {
    if (failClear) throw StateError('channel mati');
    _log.add('notif.clearAll');
  }

  @override
  Future<List<InstalledApp>> getInstalledApps() async => const [];
  @override
  Future<Uint8List?> getAppIcon(String packageName) async => null;
  @override
  Stream<void> get onQueueChanged => const Stream.empty();
}

class _Reminders implements ReminderService {
  bool fail = false;
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> syncAll(List<DueItem> items) async {}
  @override
  Future<void> cancelAll() async {
    if (fail) throw StateError('plugin error');
    _log.add('reminders.cancelAll');
  }
}

class _Store extends InMemorySecureStore {
  bool failDeleteAll = false;
  @override
  Future<void> deleteAll() async {
    if (failDeleteAll) throw StateError('keystore error');
    _log.add('secure.deleteAll');
    await super.deleteAll();
  }
}

class _Files extends TempFiles {
  @override
  Future<int> sweep() async {
    _log.add('files.sweep');
    return 0;
  }

  @override
  Future<void> deleteRestoreLeftovers() async => _log.add('files.restoreLeftovers');
}

void main() {
  late AppDatabase db;
  late _Notif notif;
  late _Reminders reminders;
  late _Store store;
  late SecurePinService pin;
  late DataWipeService service;

  setUp(() async {
    _log.clear();
    db = AppDatabase(NativeDatabase.memory());
    notif = _Notif();
    reminders = _Reminders();
    store = _Store();
    pin = SecurePinService(store, iterations: 1, useIsolate: false);
    service = DataWipeService(
      notif: notif,
      clearNotif: notif.clearAll,
      reminders: reminders,
      database: () {
        _log.add('db.reset');
        return db;
      },
      secureStore: store,
      pin: pin,
      tempFiles: _Files(),
    );
    await pin.setPin('123456');
    await SettingsRepository(db).setString(SettingKeys.nickname, 'Ipin');
    await SettingsRepository(db).setBool(SettingKeys.bioEnabled, true);
    await SettingsRepository(db).setBool(SettingKeys.autoCaptureEnabled, true);
    await SettingsRepository(db).setBool(SettingKeys.notifRecordEnabled, true);
    await NotifRepository(db).upsertSource(packageName: 'id.dana', appLabel: 'DANA');
    await NotifRepository(db).addRecord(packageName: 'id.dana', title: 't', body: 'b', postedAt: DateTime(2026));
  });

  tearDown(() => db.close());

  test('semua langkah dipanggil berurutan & data kembali seperti baru', () async {
    final failed = await service.wipeAll();
    expect(failed, isEmpty);
    expect(_log, [
      'notif.clearAll',
      'notif.enabled:false',
      'notif.watch:0',
      'reminders.cancelAll',
      'db.reset',
      'secure.deleteAll',
      'files.sweep',
      'files.restoreLeftovers',
    ]);
    // DB: pengaturan & sumber notifikasi kosong, seed bawaan ada lagi.
    expect(await SettingsRepository(db).getString(SettingKeys.nickname), isNull);
    expect(await SettingsRepository(db).getBool(SettingKeys.bioEnabled), isNull);
    // Setting catat otomatis & rekam ikut hilang → runner tidak menyalakan lagi.
    expect(await SettingsRepository(db).getBool(SettingKeys.autoCaptureEnabled), isNull);
    expect(await SettingsRepository(db).getBool(SettingKeys.notifRecordEnabled), isNull);
    expect(await db.select(db.notifSources).get(), isEmpty);
    expect(await db.select(db.notifRecords).get(), isEmpty);
    expect((await db.select(db.wallets).get()).map((w) => w.name), ['Cash', 'BCA', 'GoPay', 'Dana']);
    // Semua tabel lain (termasuk tabel yang nanti ditambah) kosong.
    for (final t in db.allTables) {
      if (t.actualTableName == 'wallets' || t.actualTableName == 'categories') continue;
      final n = await db.customSelect('SELECT COUNT(*) AS n FROM ${t.actualTableName}').getSingle();
      expect(n.read<int>('n'), 0, reason: t.actualTableName);
    }
    // PIN & salt hilang.
    expect(store.values, isEmpty);
    expect(await pin.hasPin(), isFalse);
  });

  test('satu langkah gagal → langkah lain tetap jalan', () async {
    notif.failClear = true;
    reminders.fail = true;
    final failed = await service.wipeAll();
    expect(failed, {WipeStep.notif, WipeStep.reminders});
    // clearAll gagal → pengaman: sakelar mati & paket kosong tetap dikirim.
    expect(_log,
        containsAllInOrder(['notif.enabled:false', 'notif.watch:0', 'db.reset', 'secure.deleteAll', 'files.sweep']));
    expect(await db.select(db.notifSources).get(), isEmpty);
    expect(await pin.hasPin(), isFalse);
  });

  test('deleteAll gagal → cadangan hapus PIN satu per satu', () async {
    store.failDeleteAll = true;
    final failed = await service.wipeAll();
    expect(failed, isEmpty);
    expect(await pin.hasPin(), isFalse);
    expect(store.values.containsKey(PinStorageKeys.pin), isFalse);
  });

  test('DB gagal → berhenti: PIN & file TIDAK dihapus (data masih ada)', () async {
    await db.close();
    final failed = await service.wipeAll();
    expect(failed, {WipeStep.database});
    expect(_log, ['notif.clearAll', 'notif.enabled:false', 'notif.watch:0', 'reminders.cancelAll', 'db.reset']);
    expect(await pin.hasPin(), isTrue);
    expect((await pin.verify('123456')).isOk, isTrue);
    db = AppDatabase(NativeDatabase.memory()); // untuk tearDown
  });

  group('folder foto struk (T-45d)', () {
    late Directory root;
    late ReceiptPhotoStore photos;

    setUp(() {
      root = Directory.systemTemp.createTempSync('wipe_receipts_test_');
      photos = ReceiptPhotoStore(documentsDir: () async => root);
    });

    tearDown(() => root.deleteSync(recursive: true));

    DataWipeService withPhotos() => DataWipeService(
          notif: notif,
          clearNotif: notif.clearAll,
          reminders: reminders,
          database: () => db,
          secureStore: store,
          pin: pin,
          tempFiles: _Files(),
          photoStore: photos,
        );

    test('folder receipts/ beserta isinya dihapus, file dokumen lain tidak', () async {
      final dir = await photos.directory();
      File('${dir.path}/1.jpg').writeAsStringSync('foto');
      Directory('${dir.path}/sub').createSync();
      final other = File('${root.path}/dompetku.sqlite')..writeAsStringSync('db');
      expect(await withPhotos().wipeAll(), isEmpty);
      expect(dir.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      expect(_log, containsAllInOrder(['secure.deleteAll', 'files.sweep', 'files.restoreLeftovers']));
    });

    test('folder belum ada → tetap beres', () async {
      expect(await withPhotos().wipeAll(), isEmpty);
    });

    test('DB gagal → foto struk TIDAK dihapus', () async {
      final dir = await photos.directory();
      final f = File('${dir.path}/1.jpg')..writeAsStringSync('foto');
      await db.close();
      expect(await withPhotos().wipeAll(), {WipeStep.database});
      expect(f.existsSync(), isTrue);
      db = AppDatabase(NativeDatabase.memory()); // untuk tearDown
    });
  });

  group('langkah capture (clipboard & Share, QA T-39 S6)', () {
    DataWipeService withCapture({bool failClear = false}) => DataWipeService(
          notif: notif,
          clearNotif: notif.clearAll,
          reminders: reminders,
          database: () {
            _log.add('db.reset');
            return db;
          },
          secureStore: store,
          pin: pin,
          tempFiles: _Files(),
          clearCapture: () async {
            if (failClear) throw StateError('channel capture mati');
            _log.add('capture.clear');
          },
          rememberClipboard: () async {
            // Harus SETELAH settings dikosongkan supaya tidak ikut terhapus.
            await SettingsRepository(db).setString(SettingKeys.captureClipStamp, '42');
            _log.add('capture.remember');
          },
        );

    test('antrean dibuang sebelum DB, stamp clipboard dicatat setelah DB', () async {
      expect(await withCapture().wipeAll(), isEmpty);
      expect(_log, [
        'notif.clearAll',
        'notif.enabled:false',
        'notif.watch:0',
        'capture.clear',
        'reminders.cancelAll',
        'db.reset',
        'capture.remember',
        'secure.deleteAll',
        'files.sweep',
        'files.restoreLeftovers',
      ]);
      expect(await SettingsRepository(db).getString(SettingKeys.captureClipStamp), '42');
    });

    test('gagal → tidak memblokir langkah lain', () async {
      final failed = await withCapture(failClear: true).wipeAll();
      expect(failed, {WipeStep.capture});
      expect(_log, containsAllInOrder(['db.reset', 'capture.remember', 'secure.deleteAll', 'files.sweep']));
      expect(await pin.hasPin(), isFalse);
    });
  });
}
