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

class FakeListener implements NotifListenerService {
  final queue = <RawNotif>[];
  final events = StreamController<List<RawNotif>>.broadcast();
  final watched = <List<String>>[];
  final enabledCalls = <bool>[];
  int drains = 0;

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
  Future<List<RawNotif>> drainQueue() async {
    drains++;
    final out = List.of(queue);
    queue.clear();
    return out;
  }

  @override
  Future<List<InstalledApp>> getInstalledApps() async => const [];

  @override
  Future<Uint8List?> getAppIcon(String packageName) async => null;

  @override
  Stream<List<RawNotif>> get onNewNotifications => events.stream;
}

const bca = 'com.bca.mybca.omni.android';
const sea = 'id.co.bankbkemobile.digitalbank';
final posted = DateTime(2026, 12, 10, 9, 30);

RawNotif income({String pkg = bca, DateTime? at}) => RawNotif(
      packageName: pkg,
      title: 'Catatan Finansial',
      body: 'Pemasukan sebesar IDR 100,000.00 dari A****** P****.',
      postedAt: at ?? posted,
    );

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
    listener.queue.add(income());
    final r = await ingest.drain();
    expect(r.drafts, 0);
    expect(await drafts(), isEmpty);
    expect(await records(), isEmpty);
  });

  test('terbaca → draft (dompet dari pemetaan); tak terbaca → tidak ada draft', () async {
    await settings.setBool(SettingKeys.autoCaptureEnabled, true);
    listener.queue.addAll([income(), unreadable()]);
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
    await ingest.process([income(at: posted.add(const Duration(minutes: 1)))]);
    expect((await drafts()).length, 2);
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
      listener.queue.add(income());
      c.listen(notifIngestRunnerProvider, (_, __) {});
      await until(() => listener.drains == 1 && listener.enabledCalls.isNotEmpty);
      expect(listener.watched.last, [bca]);
      expect(listener.enabledCalls.last, isTrue);
      await until(() => listener.queue.isEmpty);

      listener.events.add([income(at: posted.add(const Duration(hours: 1)))]);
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
