import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/backup/backup_controller.dart';
import 'package:dompetku/features/backup/backup_screen.dart';
import 'package:dompetku/features/backup/widgets/backup_sections.dart';
import 'package:dompetku/services/backup_cipher.dart';
import 'package:dompetku/services/backup_gateways.dart';
import 'package:dompetku/services/backup_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../unit/services/fakes.dart';
import '../../helpers.dart';

class FakeBackupService implements BackupService {
  FakeBackupService({this.canEncrypt = true});

  @override
  bool canEncrypt;

  final createCalls = <String?>[];
  final restoreCalls = <String?>[];
  BackupInspection inspection = const BackupInspection(encrypted: false, schemaVersion: 3);
  BackupException? inspectError;
  String correctPassword = 'rahasia1';

  @override
  Future<BackupFile> createBackup({String? password}) async {
    createCalls.add(password);
    return BackupFile(
      path: '/cache/b.dompetku',
      fileName: 'b.dompetku',
      sizeBytes: 10,
      createdAt: DateTime(2026, 12, 8, 10, 5),
      encrypted: password != null,
    );
  }

  @override
  Future<BackupInspection> inspect(String path) async {
    if (inspectError != null) throw inspectError!;
    return inspection;
  }

  @override
  Future<void> restore(String path, {String? password}) async {
    restoreCalls.add(password);
    if (inspection.encrypted && password != correctPassword) {
      throw BackupException(BackupError.wrongPassword);
    }
  }
}

void main() {
  late FakeBackupService service;
  late FakeShareGateway share;
  late FakeFilePickerGateway picker;

  setUp(() {
    service = FakeBackupService();
    share = FakeShareGateway();
    picker = FakeFilePickerGateway(path: '/download/backup.dompetku');
  });

  Future<ProviderContainer> pump(WidgetTester tester) => pumpApp(
        tester,
        const BackupScreen(),
        size: const Size(390, 1400),
        overrides: [
          backupServiceProvider.overrideWithValue(service),
          shareGatewayProvider.overrideWithValue(share),
          filePickerGatewayProvider.overrideWithValue(picker),
        ],
      );

  BrutalButton button(WidgetTester tester, String label) =>
      tester.widget<BrutalButton>(find.widgetWithText(BrutalButton, label));

  Future<void> typeInto(WidgetTester tester, String label, String text) => tester.enterText(
      find.descendant(of: find.widgetWithText(BrutalTextField, label), matching: find.byType(TextField)), text);

  testWidgets('buat backup → bagikan → simpan waktu backup terakhir', (tester) async {
    final container = await pump(tester);
    expect(find.text('Belum pernah backup'), findsOneWidget);

    await tester.tap(find.text('Buat backup'));
    await tester.pumpAndSettle();

    expect(service.createCalls, [null]);
    expect(share.shared, ['/cache/b.dompetku']);
    expect(find.text(BackupController.successCreate), findsOneWidget);
    expect(await container.read(settingsRepositoryProvider).getInt(SettingKeys.lastBackupAt),
        DateTime(2026, 12, 8, 10, 5).millisecondsSinceEpoch);
    expect(find.text('Terakhir backup: 8 Des 2026, 10.05'), findsOneWidget);
  });

  testWidgets('share sheet ditutup → info, waktu backup tidak disimpan', (tester) async {
    share.outcome = ShareOutcome.dismissed;
    final container = await pump(tester);
    await tester.tap(find.text('Buat backup'));
    await tester.pumpAndSettle();
    expect(find.text(BackupController.dismissedCreate), findsOneWidget);
    expect(await container.read(settingsRepositoryProvider).getInt(SettingKeys.lastBackupAt), isNull);
  });

  testWidgets('password: harus sama & minimal 6 karakter', (tester) async {
    await pump(tester);
    expect(find.widgetWithText(BrutalTextField, 'Password backup'), findsNothing);
    await tester.tap(find.byType(BrutalToggle));
    await tester.pumpAndSettle();

    await typeInto(tester, 'Password backup', 'rahasia1');
    await typeInto(tester, 'Ulangi password', 'rahasia2');
    await tester.tap(find.text('Buat backup'));
    await tester.pumpAndSettle();
    expect(find.text('Password-nya belum sama. Cek lagi ya.'), findsOneWidget);
    expect(service.createCalls, isEmpty);

    await typeInto(tester, 'Ulangi password', 'rahasia1');
    await tester.tap(find.text('Buat backup'));
    await tester.pumpAndSettle();
    expect(service.createCalls, ['rahasia1']);
  });

  testWidgets('enkripsi tidak tersedia → sakelar password disembunyikan', (tester) async {
    service.canEncrypt = false;
    await pump(tester);
    expect(find.byType(BrutalToggle), findsNothing);
    expect(find.text('Kunci pakai password'), findsNothing);
    await tester.tap(find.text('Buat backup'));
    await tester.pumpAndSettle();
    expect(service.createCalls, [null]);
  });

  testWidgets('pulihkan: konfirmasi dulu, Batal tidak mengubah apa pun', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Pulihkan dari file'));
    await tester.pumpAndSettle();
    expect(picker.calls, 1);
    expect(find.textContaining('Data sekarang akan diganti'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(service.restoreCalls, isEmpty);

    await tester.tap(find.text('Pulihkan dari file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, ganti data'));
    await tester.pumpAndSettle();
    expect(service.restoreCalls, [null]);
    expect(find.text(BackupController.successRestore), findsOneWidget);
  });

  testWidgets('backup berpassword: salah → diminta ulang, benar → pulih', (tester) async {
    service.inspection = BackupInspection(encrypted: true, schemaVersion: 3, createdAt: DateTime(2026, 12, 1, 9));
    await pump(tester);
    await tester.tap(find.text('Pulihkan dari file'));
    await tester.pumpAndSettle();
    expect(find.textContaining('backup tanggal 1 Des 2026, 09.00'), findsOneWidget);
    await tester.tap(find.text('Ya, ganti data'));
    await tester.pumpAndSettle();

    await typeInto(tester, 'Password backup', 'salah123');
    await tester.tap(find.text('Buka backup'));
    await tester.pumpAndSettle();
    expect(find.text('Password salah. Coba lagi ya.'), findsOneWidget);

    await typeInto(tester, 'Password backup', 'rahasia1');
    await tester.tap(find.text('Buka backup'));
    await tester.pumpAndSettle();
    expect(service.restoreCalls, ['salah123', 'rahasia1']);
    expect(find.text(BackupController.successRestore), findsOneWidget);
  });

  testWidgets('file bukan backup → pesan ramah, tanpa dialog', (tester) async {
    service.inspectError = BackupException(BackupError.notBackup);
    await pump(tester);
    await tester.tap(find.text('Pulihkan dari file'));
    await tester.pumpAndSettle();
    expect(find.text(BackupException.defaultMessage(BackupError.notBackup)), findsOneWidget);
    expect(find.textContaining('Data sekarang akan diganti'), findsNothing);
  });

  testWidgets('batal memilih file → tidak terjadi apa-apa', (tester) async {
    picker.path = null;
    await pump(tester);
    await tester.tap(find.text('Pulihkan dari file'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(BackupStatusCard), findsNothing);
  });

  testWidgets('gateway tidak tersedia → tombol nonaktif', (tester) async {
    share.isAvailable = false;
    picker.isAvailable = false;
    await pump(tester);
    expect(button(tester, 'Buat backup').onPressed, isNull);
    expect(button(tester, 'Pulihkan dari file').onPressed, isNull);
  });

  testWidgets('provider bawaan: plugin nyata → tombol & sakelar aktif, tanpa teks "belum aktif"', (tester) async {
    await pumpApp(tester, const BackupScreen(), size: const Size(390, 1400));
    expect(button(tester, 'Buat backup').onPressed, isNotNull);
    expect(button(tester, 'Pulihkan dari file').onPressed, isNotNull);
    expect(tester.widget<BrutalToggle>(find.byType(BrutalToggle)).onChanged, isNotNull);
    expect(find.textContaining('belum aktif'), findsNothing);
    expect(find.textContaining('Belum tersedia'), findsNothing);
  });

  test('provider bawaan memakai implementasi nyata', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(shareGatewayProvider), isA<SharePlusGateway>());
    expect(container.read(filePickerGatewayProvider), isA<FilePickerGatewayImpl>());
    expect(container.read(backupCipherProvider), isA<AesGcmBackupCipher>());
    expect(container.read(backupServiceProvider).canEncrypt, isTrue);
  });

  testWidgets('target sentuh ≥ 44 px', (tester) async {
    await pump(tester);
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Buat backup'));
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Pulihkan dari file'));
    expectMinTouch(tester, find.byType(BrutalToggle));
    expect(AppSize.minTouch, 44);
  });
}
