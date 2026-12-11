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
        case 'peekQueue':
          return [...queue];
        case 'ackQueue':
          final ids = (call.arguments as Map)['ids'] as List;
          queue.removeWhere((m) => ids.contains(m['id']));
          return null;
        case 'clearAll':
          queue.clear();
          return null;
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

  test('peekQueue tidak menghapus; ackQueue menghapus per id', () async {
    queue.add({'id': 7, 'packageName': 'p', 'title': 'T', 'body': 'B', 'postedAt': 1000, 'key': 'k'});
    queue.add({'id': 8, 'packageName': 'p', 'title': 'T2', 'body': 'B2', 'postedAt': 2000, 'key': ''});
    final s = MethodChannelNotifListenerService();
    final got = await s.peekQueue();
    expect(got.first.body, 'B');
    expect(got.first.queueId, 7);
    expect(got.first.key, 'k');
    expect(got.last.key, isNull, reason: 'key kosong → null');
    expect(got.first.postedAt, DateTime.fromMillisecondsSinceEpoch(1000));
    expect(await s.peekQueue(), hasLength(2));

    await s.ackQueue([7]);
    expect(calls.last.arguments, {
      'ids': [7]
    });
    expect((await s.peekQueue()).single.queueId, 8);
    calls.clear();
    await s.ackQueue(const []);
    expect(calls, isEmpty, reason: 'ack kosong tidak memanggil native');

    await s.clearAll();
    expect(calls.single.method, 'clearAll');
    expect(await s.peekQueue(), isEmpty);
  });

  test('ping event diteruskan ke semua pendengar tanpa mengambil antrean', () async {
    late MockStreamHandlerEventSink sink;
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(onListen: (args, s) => sink = s),
    );
    final s = MethodChannelNotifListenerService();
    var a = 0, b = 0;
    final subA = s.onQueueChanged.listen((_) => a++);
    final subB = s.onQueueChanged.listen((_) => b++);
    await pumpEventQueue();

    sink.success(1);
    await pumpEventQueue();
    sink.success(2);
    await pumpEventQueue();

    expect(a, 2);
    expect(b, 2);
    expect(calls.where((c) => c.method == 'peekQueue'), isEmpty);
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
    expect(await s.peekQueue(), isEmpty);
    await s.ackQueue(const [1]);
    await s.clearAll();
    expect(await s.getInstalledApps(), isEmpty);
    expect(await s.getAppIcon('x'), isNull);
    expect(await s.onQueueChanged.isEmpty, isTrue);
  });
}
