// Pipa notifikasi → rekaman & draft (T-33): notif tak terbaca tidak membuat
// draft, duplikat tidak dobel, rekaman tersimpan, sumber nonaktif
// diabaikan, dan sinkron pengaturan listener native.
import 'dart:async';
import 'dart:typed_data';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/services/notif/notif_ingest.dart';
import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../repositories/test_db.dart';

/// Antrean palsu dengan semantik native: peek tidak menghapus, ack
/// menghapus per id, item dibuang setelah [maxAttempts] kali di-peek.
class FakeListener implements NotifListenerService {
  final queue = <RawNotif>[];
  final attempts = <int, int>{};
  final events = StreamController<void>.broadcast();
  final watched = <List<String>>[];
  final enabledCalls = <bool>[];
  final acked = <List<int>>[];
  int drains = 0;
  int cleared = 0;
  bool failAck = false;
  int _seq = 0;
  static const maxAttempts = 5;

  /// Tambah ke antrean dengan id baru (seperti listener native).
  void post(RawNotif n) => queue.add(RawNotif(
      packageName: n.packageName, title: n.title, body: n.body, postedAt: n.postedAt, key: n.key, queueId: ++_seq));

  @override
  bool get isSupported => true;

  @override
  Future<bool> isPermissionGranted() async => true;

  @override
  Future<void> openPermissionSettings() async {}

  @override
  Future<void> setWatchedPackages(List<String> packages) async => watched.add(packages);

  @override
  Future<void> setEnabled(bool enabled) async => enabledCalls.add(enabled);

  @override
  Future<List<RawNotif>> peekQueue() async {
    drains++;
    queue.removeWhere((n) => (attempts[n.queueId!] ?? 0) >= maxAttempts);
    for (final n in queue) {
      attempts[n.queueId!] = (attempts[n.queueId!] ?? 0) + 1;
    }
    return List.of(queue);
  }

  @override
  Future<void> ackQueue(List<int> ids) async {
    if (failAck) throw StateError('app dimatikan sebelum ack');
    acked.add(ids);
    queue.removeWhere((n) => ids.contains(n.queueId));
  }

  @override
  Future<void> clearAll() async {
    cleared++;
    queue.clear();
    watched.add(const []);
    enabledCalls.add(false);
  }

  @override
  Future<List<InstalledApp>> getInstalledApps() async => const [];

  @override
  Future<Uint8List?> getAppIcon(String packageName) async => null;

  @override
  Stream<void> get onQueueChanged => events.stream;
}

/// Repository yang gagal (bukan DataException) untuk isi tertentu.
class FlakyNotifRepository extends NotifRepository {
  FlakyNotifRepository(super.db, {required this.failBody});
  final String failBody;
  int failures = 0;

  @override
  Future<int?> addDraft({
    required String packageName,
    required String title,
    required String body,
    required DateTime postedAt,
    required TxType type,
    required int amount,
    String? counterparty,
    String? key,
    bool requireSource = true,
  }) {
    if (body == failBody) {
      failures++;
      throw StateError('disk penuh');
    }
    return super.addDraft(
        packageName: packageName,
        title: title,
        body: body,
        postedAt: postedAt,
        type: type,
        amount: amount,
        counterparty: counterparty,
        key: key,
        requireSource: requireSource);
  }
}

const bca = 'com.bca.mybca.omni.android';
const sea = 'id.co.bankbkemobile.digitalbank';
final posted = DateTime(2026, 12, 10, 9, 30);

RawNotif income({String pkg = bca, DateTime? at, String? key, String body = 'Pemasukan sebesar IDR 100,000.00 dari A****** P****.'}) =>
    RawNotif(packageName: pkg, title: 'Catatan Finansial', body: body, postedAt: at ?? posted, key: key);

RawNotif unreadable({String pkg = bca}) =>
    RawNotif(packageName: pkg, title: 'Promo', body: 'Ada promo seru buat kamu hari ini!', postedAt: posted);

Future<void> until(bool Function() cond) async {
  for (var i = 0; i < 200 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(cond(), isTrue, reason: 'kondisi tidak tercapai');
}

void main() {
  late AppDatabase db;
  late FakeListener listener;
  late NotifRepository notifs;
  late SettingsRepository settings;
  late NotifIngest ingest;

  setUp(() async {
    db = newTestDb();
    listener = FakeListener();
    notifs = NotifRepository(db);
    settings = SettingsRepository(db);
    ingest = NotifIngest(listener: listener, notifs: notifs, settings: settings);
    await notifs.upsertSource(packageName: bca, appLabel: 'myBCA', walletId: bcaId);
    await notifs.upsertSource(packageName: sea, appLabel: 'SeaBank', enabled: false);
  });
  tearDown(() async {
    await listener.events.close();
    await db.close();
  });

  Future<List<NotifDraft>> drafts() => db.select(db.notifDrafts).get();
  Future<List<NotifRecord>> records() => db.select(db.notifRecords).get();

  test('catat otomatis mati → tidak ada draft maupun rekaman', () async {
    listener.post(income());
    final r = await ingest.drain();
    expect(r.drafts, 0);
    expect(await drafts(), isEmpty);
    expect(await records(), isEmpty);
  });

  test('terbaca → draft (dompet dari pemetaan); tak terbaca → tidak ada draft', () async {
    await settings.setBool(SettingKeys.autoCaptureEnabled, true);
    listener.post(income());
    listener.post(unreadable());
    final r = await ingest.drain();
    expect(r.drafts, 1);
    final list = await drafts();
    expect(list.single.amount, 100000);
    expect(list.single.type, TxType.income);
    expect(list.single.counterparty, 'A****** P****');
    expect(list.single.walletId, bcaId);
    expect(await db.select(db.transactions).get(), isEmpty, reason: 'selalu lewat draft');
  });

  test('notifikasi sama tidak jadi draft dua kali', () async {
    await settings.setBool(SettingKeys.autoCaptureEnabled, true);
    await ingest.process([income()]);
    final again = await ingest.process([income()]);
    expect(again.drafts, 0);
    expect((await drafts()).length, 1);
    // Isi sama > 10 menit kemudian (tanpa key sama) → transaksi baru.
    await ingest.process([income(at: posted.add(const Duration(minutes: 11)))]);
    expect((await drafts()).length, 2);
  });

  group('Q3-1 dedupe lewat pipa', () {
    setUp(() => settings.setBool(SettingKeys.autoCaptureEnabled, true));

    test('update notifikasi (key sama, postTime beda) → 1 draft', () async {
      listener.post(income(key: 'k1'));
      listener.post(income(key: 'k1', at: posted.add(const Duration(minutes: 2))));
      final r = await ingest.drain();
      expect(r.drafts, 1);
      expect((await drafts()).length, 1);
      expect(listener.queue, isEmpty, reason: 'duplikat juga di-ack');
    });

    test('post ulang dengan key sama → 1 draft', () async {
      listener.post(income(key: 'k1'));
      await ingest.drain();
      listener.post(income(key: 'k1'));
      expect((await ingest.drain()).drafts, 0);
      expect((await drafts()).length, 1);
    });

    test('dua transaksi berbeda (nominal sama, key beda, waktu jauh) → 2 draft', () async {
      listener.post(income(key: 'k1'));
      listener.post(income(key: 'k2', at: posted.add(const Duration(hours: 2))));
      expect((await ingest.drain()).drafts, 2);
    });
  });

  group('Q3-2 notifikasi tidak hilang', () {
    test('error di item ke-2 tidak menghentikan item ke-3; item gagal tetap di antrean', () async {
      final flaky = FlakyNotifRepository(db, failBody: 'Pemasukan sebesar IDR 2,000.00 dari B.');
      ingest = NotifIngest(listener: listener, notifs: flaky, settings: settings);
      await settings.setBool(SettingKeys.autoCaptureEnabled, true);
      await settings.setBool(SettingKeys.notifRecordEnabled, true);
      listener.post(income(body: 'Pemasukan sebesar IDR 1,000.00 dari A.'));
      listener.post(income(body: 'Pemasukan sebesar IDR 2,000.00 dari B.'));
      listener.post(income(body: 'Pemasukan sebesar IDR 3,000.00 dari C.'));

      final r = await ingest.drain();
      expect(r.drafts, 2);
      expect(r.failed, 1);
      expect((await drafts()).map((d) => d.amount), unorderedEquals([1000, 3000]));
      expect(listener.acked.single, [1, 3]);
      expect(listener.queue.single.queueId, 2);
      // Teks mentah item gagal tetap tersimpan.
      expect((await records()).length, 3);

      // Ingest berikutnya mencoba lagi; batas percobaan → dibuang native.
      for (var i = 0; i < 6; i++) {
        await ingest.drain();
      }
      expect(flaky.failures, FakeListener.maxAttempts);
      expect(listener.queue, isEmpty);
      expect((await records()).length, 3, reason: 'rekaman tidak dobel');
    });

    test('proses terputus sebelum ack → diproses lagi tanpa draft/rekaman dobel', () async {
      await settings.setBool(SettingKeys.autoCaptureEnabled, true);
      await settings.setBool(SettingKeys.notifRecordEnabled, true);
      listener.post(income(key: 'k1'));
      listener.post(unreadable());
      listener.failAck = true;
      expect((await ingest.drain()).drafts, 1);
      expect(listener.queue, hasLength(2), reason: 'belum di-ack → tidak hilang');

      listener.failAck = false;
      final again = await ingest.drain();
      expect(again.drafts, 0);
      expect(again.doneIds, hasLength(2));
      expect(listener.queue, isEmpty);
      expect((await drafts()).length, 1);
      expect((await records()).length, 2);
    });

    test('clearAll membersihkan listener native & rekaman', () async {
      await settings.setBool(SettingKeys.notifRecordEnabled, true);
      listener.post(income());
      await ingest.drain();
      listener.post(unreadable());
      await ingest.clearAll();
      expect(listener.cleared, 1);
      expect(listener.queue, isEmpty);
      expect(await records(), isEmpty);
    });
  });

  test('sumber nonaktif/tak terdaftar diabaikan', () async {
    await settings.setBool(SettingKeys.autoCaptureEnabled, true);
    final r = await ingest.process([income(pkg: sea), income(pkg: 'com.lain')]);
    expect(r.drafts, 0);
    expect(await drafts(), isEmpty);
  });

  test('rekam nyala → teks mentah tersimpan (termasuk yang tak terbaca), tanpa draft kalau catat otomatis mati',
      () async {
    await settings.setBool(SettingKeys.notifRecordEnabled, true);
    final r = await ingest.process([income(), unreadable()]);
    expect(r.records, 2);
    final rec = await records();
    expect(rec.map((e) => e.title), containsAll(['Catatan Finansial', 'Promo']));
    expect(await drafts(), isEmpty);
  });

  test('NotifListenerConfig: paket aktif saja; nyala jika catat ATAU rekam', () async {
    final sources = await db.select(db.notifSources).get();
    final off = NotifListenerConfig.of(sources, autoCapture: false, record: false);
    expect(off.packages, [bca]);
    expect(off.enabled, isFalse);
    expect(NotifListenerConfig.of(sources, autoCapture: false, record: true).enabled, isTrue);
    expect(NotifListenerConfig.of(sources, autoCapture: true, record: false).enabled, isTrue);
  });

  group('notifIngestRunnerProvider', () {
    late ProviderContainer c;

    setUp(() {
      c = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        notifListenerServiceProvider.overrideWithValue(listener),
      ]);
    });
    tearDown(() => c.dispose());

    test('kuras saat mulai, ikuti event, sinkron paket & sakelar', () async {
      await settings.setBool(SettingKeys.autoCaptureEnabled, true);
      listener.post(income());
      c.listen(notifIngestRunnerProvider, (_, __) {});
      await until(() => listener.drains == 1 && listener.enabledCalls.isNotEmpty);
      expect(listener.watched.last, [bca]);
      expect(listener.enabledCalls.last, isTrue);
      await until(() => listener.queue.isEmpty);

      listener.post(income(at: posted.add(const Duration(hours: 1))));
      listener.events.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect((await drafts()).length, 2);

      await notifs.setSourceEnabled(sea, true);
      await until(() => listener.watched.last.length == 2);
      expect(listener.watched.last, [sea, bca]..sort());

      await settings.setBool(SettingKeys.autoCaptureEnabled, false);
      await until(() => listener.enabledCalls.last == false);
      await settings.setBool(SettingKeys.notifRecordEnabled, true);
      await until(() => listener.enabledCalls.last == true);
    });
  });
}
