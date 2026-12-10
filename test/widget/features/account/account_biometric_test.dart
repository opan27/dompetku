// Sakelar "Kunci sidik jari" di Akun (QA Q-3).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/account/account_screen.dart';
import 'package:dompetku/features/account/biometric_toggle_controller.dart';
import 'package:dompetku/services/biometric_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../unit/services/fakes.dart';
import '../../helpers.dart';

final _toggle = find.byWidgetPredicate((w) => w is BrutalToggle && w.semanticLabel == 'Kunci sidik jari');

Future<ProviderContainer> _pump(WidgetTester tester, FakeBiometricService bio) =>
    pumpApp(tester, const AccountScreen(), overrides: [biometricServiceProvider.overrideWithValue(bio)]);

Future<bool> _pref(ProviderContainer c) async =>
    await c.read(settingsRepositoryProvider).getBool(SettingKeys.bioEnabled) ?? false;

bool _value(WidgetTester tester) => tester.widget<BrutalToggle>(_toggle).value;

void main() {
  testWidgets('perangkat tidak mendukung & belum aktif → sakelar tidak tampil', (tester) async {
    await _pump(tester, FakeBiometricService(available: false));
    expect(find.text('Kunci sidik jari'), findsNothing);
    expect(_toggle, findsNothing);
  });

  testWidgets('nyalakan → minta sidik jari dulu; berhasil → aktif', (tester) async {
    final bio = FakeBiometricService();
    final c = await _pump(tester, bio);
    expect(find.text('Kunci sidik jari'), findsOneWidget);
    expect(_value(tester), isFalse);
    expectMinTouch(tester, _toggle);

    await tester.tap(_toggle);
    await tester.pumpAndSettle();
    expect(bio.authCalls, 1);
    expect(await _pref(c), isTrue);
    expect(_value(tester), isTrue);
    expect(find.text(BioToggleMessages.enabled), findsOneWidget);
  });

  testWidgets('sidik jari gagal/batal → tetap mati', (tester) async {
    final bio = FakeBiometricService(authResult: false);
    final c = await _pump(tester, bio);
    await tester.tap(_toggle);
    await tester.pumpAndSettle();
    expect(bio.authCalls, 1);
    expect(await _pref(c), isFalse);
    expect(_value(tester), isFalse);
    expect(find.text(BioToggleMessages.failed), findsOneWidget);
  });

  testWidgets('matikan → langsung, tanpa sidik jari', (tester) async {
    final bio = FakeBiometricService();
    final c = await _pump(tester, bio);
    await c.read(settingsRepositoryProvider).setBool(SettingKeys.bioEnabled, true);
    await tester.pumpAndSettle();
    expect(_value(tester), isTrue);

    await tester.tap(_toggle);
    await tester.pumpAndSettle();
    expect(bio.authCalls, 0);
    expect(await _pref(c), isFalse);
    expect(_value(tester), isFalse);
  });

  testWidgets('masih aktif tapi sidik jari dihapus dari HP → tetap bisa dimatikan', (tester) async {
    final bio = FakeBiometricService(available: false);
    final c = await _pump(tester, bio);
    await c.read(settingsRepositoryProvider).setBool(SettingKeys.bioEnabled, true);
    await tester.pumpAndSettle();
    expect(find.text('Kunci sidik jari'), findsOneWidget);
    await tester.tap(_toggle);
    await tester.pumpAndSettle();
    expect(await _pref(c), isFalse);
  });

  testWidgets('aksesibilitas: sakelar berlabel & bisa ditap pembaca layar', (tester) async {
    final handle = tester.ensureSemantics();
    final bio = FakeBiometricService();
    await _pump(tester, bio);
    expect(
      tester.getSemantics(_toggle),
      matchesSemantics(label: 'Kunci sidik jari', hasToggledState: true, hasEnabledState: true, isEnabled: true, hasTapAction: true),
    );
    expectNoNestedButtons(tester);
    handle.dispose();
  });
}
