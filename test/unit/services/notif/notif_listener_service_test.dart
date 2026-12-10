import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dompetku/notif');
  const events = EventChannel('dompetku/notif/events');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late List<Map<String, Object?>> queue;

  setUp(() {
    calls = [];
    queue = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'isPermissionGranted':
          return true;
        case 'drainQueue':
          final out = [...queue];
          queue.clear();
          return out;
        case 'getInstalledApps':
          return [
            {'packageName': 'com.bca.mybca.omni.android', 'label': 'myBCA'},
          ];
        case 'getAppIcon':
          return Uint8List.fromList([1, 2, 3]);
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockStreamHandler(events, null);
  });

  test('meneruskan perintah ke MethodChannel dompetku/notif', () async {
    final s = MethodChannelNotifListenerService();
    expect(s.isSupported, isTrue);
    expect(await s.isPermissionGranted(), isTrue);
    await s.openPermissionSettings();
    await s.setWatchedPackages(['a.b', 'c.d']);
    await s.setEnabled(true);
    expect(calls.map((c) => c.method),
        ['isPermissionGranted', 'openPermissionSettings', 'setWatchedPackages', 'setEnabled']);
    expect(calls[2].arguments, {
      'packages': ['a.b', 'c.d']
    });
    expect(calls[3].arguments, {'enabled': true});

    final apps = await s.getInstalledApps();
    expect(apps.single.label, 'myBCA');
    expect(await s.getAppIcon('x'), [1, 2, 3]);
  });

  test('drainQueue mengubah map jadi RawNotif lalu antrean kosong', () async {
    queue.add({'packageName': 'p', 'title': 'T', 'body': 'B', 'postedAt': 1000, 'key': 'k'});
    final s = MethodChannelNotifListenerService();
    final got = await s.drainQueue();
    expect(got.single.body, 'B');
    expect(got.single.postedAt, DateTime.fromMillisecondsSinceEpoch(1000));
    expect(await s.drainQueue(), isEmpty);
  });

  test('ping event → antrean dikuras sekali, semua pendengar dapat', () async {
    late MockStreamHandlerEventSink sink;
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(onListen: (args, s) => sink = s),
    );
    final s = MethodChannelNotifListenerService();
    final a = <List<RawNotif>>[];
    final b = <List<RawNotif>>[];
    final subA = s.onNewNotifications.listen(a.add);
    final subB = s.onNewNotifications.listen(b.add);
    await pumpEventQueue();

    queue.add({'packageName': 'p', 'title': 'T', 'body': 'Pembayaran Rp 1.000', 'postedAt': 1});
    sink.success(1);
    await pumpEventQueue();
    // Ping tanpa isi baru tidak memancarkan list kosong.
    sink.success(2);
    await pumpEventQueue();

    expect(a.length, 1);
    expect(b.length, 1);
    expect(a.single.single.body, 'Pembayaran Rp 1.000');
    expect(calls.where((c) => c.method == 'drainQueue').length, 2);
    await subA.cancel();
    await subB.cancel();
  });

  test('no-op aman dipanggil', () async {
    const s = NoopNotifListenerService();
    expect(s.isSupported, isFalse);
    expect(await s.isPermissionGranted(), isFalse);
    await s.setEnabled(true);
    await s.setWatchedPackages(const []);
    await s.openPermissionSettings();
    expect(await s.drainQueue(), isEmpty);
    expect(await s.getInstalledApps(), isEmpty);
    expect(await s.getAppIcon('x'), isNull);
    expect(await s.onNewNotifications.isEmpty, isTrue);
  });
}
