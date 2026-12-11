// Helper bersama test layar Catat otomatis.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/auto_capture/auto_capture_screen.dart';
import 'package:dompetku/services/backup_gateways.dart';
import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

class FakeNotifListener implements NotifListenerService {
  FakeNotifListener({this.isSupported = true, this.granted = false, List<InstalledApp>? apps})
      : apps = apps ?? defaultApps;

  @override
  final bool isSupported;
  bool granted;
  List<InstalledApp> apps;
  int settingsOpened = 0;
  final iconRequests = <String>{};

  @override
  Future<bool> isPermissionGranted() async => granted;

  @override
  Future<void> openPermissionSettings() async => settingsOpened++;

  @override
  Future<void> setWatchedPackages(List<String> packages) async {}

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Future<List<RawNotif>> peekQueue() async => const [];

  @override
  Future<void> ackQueue(List<int> ids) async {}

  @override
  Future<void> clearAll() async {}

  @override
  Future<List<InstalledApp>> getInstalledApps() async => apps;

  @override
  Future<Uint8List?> getAppIcon(String packageName) async {
    iconRequests.add(packageName);
    return null;
  }

  @override
  Stream<void> get onQueueChanged => const Stream.empty();
}

const defaultApps = [
  InstalledApp(packageName: 'id.dana', label: 'DANA'),
  InstalledApp(packageName: 'com.gojek.app', label: 'Gojek'),
  InstalledApp(packageName: 'com.bca.mybca.omni.android', label: 'myBCA'),
  InstalledApp(packageName: 'id.co.bankbkemobile.digitalbank', label: 'SeaBank'),
];

class FakeShare implements ShareGateway {
  @override
  bool get isAvailable => true;
  final shared = <String>[];

  /// Isi file saat dibagikan (file sementara dihapus setelah share).
  final contents = <String, String>{};

  @override
  Future<ShareOutcome> shareFile(String path, {required String mimeType, String? subject, String? text}) async {
    shared.add(path);
    final f = File(path);
    if (f.existsSync()) contents[path] = f.readAsStringSync();
    return ShareOutcome.shared;
  }
}

Future<ProviderContainer> pumpAutoCapture(
  WidgetTester tester, {
  FakeNotifListener? listener,
  Future<void> Function(ProviderContainer c)? seed,
  Size size = const Size(390, 844),
}) async {
  final c = await pumpApp(
    tester,
    const AutoCaptureScreen(),
    size: size,
    overrides: [
      notifListenerServiceProvider.overrideWithValue(listener ?? FakeNotifListener()),
      shareGatewayProvider.overrideWithValue(FakeShare()),
    ],
  );
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
  return c;
}

Finder inSheet(Finder f) => find.descendant(of: find.byType(BrutalSheet), matching: f);

final mainScrollable = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) await tester.scrollUntilVisible(f, 200, scrollable: mainScrollable);
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

Future<void> addRecords(ProviderContainer c, int n) async {
  for (var i = 0; i < n; i++) {
    await c.read(notifRepositoryProvider).addRecord(
        packageName: 'id.dana', title: 'Dana Diterima', body: 'Kamu dapat Rp 1.000 #$i', postedAt: DateTime(2026, 12, 8, 9, i));
  }
}
