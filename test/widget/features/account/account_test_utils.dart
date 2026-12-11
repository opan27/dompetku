// Helper bersama test layar Akun (T-36).
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/services/notif/notif_listener_service.dart';
import 'package:dompetku/services/reminders/reminder_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../auto_capture/auto_capture_test_utils.dart';
import '../bills/bills_test_utils.dart';

export '../auto_capture/auto_capture_test_utils.dart' show FakeNotifListener;
export '../bills/bills_test_utils.dart' show FakeReminderService;

/// Pompa app mulai di tab Akun. [android] = catat otomatis didukung;
/// [flavor] = varian build (bawaan lite, sama seperti tanpa `--flavor`).
Future<ProviderContainer> pumpAccount(
  WidgetTester tester, {
  bool android = false,
  AppFlavor flavor = AppFlavor.lite,
  FakeReminderService? reminders,
  Size size = const Size(390, 844),
}) =>
    pumpRouterApp(
      tester,
      initialLocation: AppRoutes.account,
      size: size,
      overrides: [
        appFlavorProvider.overrideWithValue(flavor),
        notifListenerServiceProvider.overrideWithValue(FakeNotifListener(isSupported: android)),
        reminderServiceProvider.overrideWithValue(reminders ?? FakeReminderService()),
      ],
    );

String currentPath(ProviderContainer c) =>
    c.read(routerProvider).routerDelegate.currentConfiguration.last.matchedLocation;

/// Baris menu Akun berlabel [label].
Finder menuRow(String label) => find.widgetWithText(BrutalMenuRow, label);

final accountScrollable = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// Gulir list Akun sampai [f] terlihat lalu ketuk.
Future<void> tapRow(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 150, scrollable: accountScrollable);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder inSheet(Finder f) => find.descendant(of: find.byType(BrutalSheet), matching: f);
