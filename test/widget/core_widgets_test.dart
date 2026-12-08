import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24), child: child))),
    );

void main() {
  group('Nominal keypad (int rupiah)', () {
    test('applyAmountDigits & removeAmountDigit', () {
      expect(applyAmountDigits(0, '000'), 0);
      expect(applyAmountDigits(0, '5'), 5);
      expect(applyAmountDigits(25, '000'), 25000);
      expect(removeAmountDigit(25000), 2500);
      expect(removeAmountDigit(7), 0);
      // Maks 11 digit.
      expect(applyAmountDigits(12345678901, '2'), 12345678901);
      expect(applyAmountDigits(123456789, '000'), 123456789);
    });
  });

  testWidgets('BrutalButton memanggil onPressed & bergeser saat ditekan', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(BrutalButton(label: 'Simpan', onPressed: () => taps++)));
    final before = tester.getTopLeft(find.text('Simpan'));
    final gesture = await tester.startGesture(tester.getCenter(find.text('Simpan')));
    await tester.pumpAndSettle();
    final pressed = tester.getTopLeft(find.text('Simpan'));
    expect(pressed.dx, greaterThan(before.dx));
    expect(pressed.dy, greaterThan(before.dy));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(tester.getSize(find.byType(BrutalPressable)).height, greaterThanOrEqualTo(AppSize.minTouch));
  });

  testWidgets('BrutalButton nonaktif tidak memanggil apa pun', (tester) async {
    await tester.pumpWidget(_wrap(const BrutalButton(label: 'Simpan', onPressed: null)));
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    expect(tester.getSemantics(find.byType(BrutalPressable)), matchesSemantics(
      label: 'Simpan', isButton: true, hasEnabledState: true, isEnabled: false,
    ));
  });

  testWidgets('BrutalIconButton punya label & tooltip, area sentuh ≥ 44', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(BrutalIconButton(
      icon: const BrutalIcon(BrutalIcons.back),
      label: 'Kembali',
      onPressed: () => taps++,
    )));
    expect(find.bySemanticsLabel('Kembali'), findsOneWidget);
    expect(find.byTooltip('Kembali'), findsOneWidget);
    final size = tester.getSize(find.byType(BrutalIconButton));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
    await tester.tap(find.byType(BrutalIconButton));
    expect(taps, 1);
  });

  testWidgets('BrutalChip filter: area sentuh ≥ 44 dan bisa ditekan', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(Row(mainAxisSize: MainAxisSize.min, children: [
      const BrutalChip(label: 'JEBOL', color: AppColors.red),
      BrutalChip(label: 'Semua', selected: true, onTap: () => taps++),
    ])));
    expect(find.text('JEBOL'), findsOneWidget);
    expect(tester.getSize(find.byType(BrutalPressable)).height, greaterThanOrEqualTo(44));
    await tester.tap(find.text('Semua'));
    expect(taps, 1);
  });

  testWidgets('BrutalTabs mengganti nilai', (tester) async {
    var value = 'out';
    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (context, setState) => BrutalTabs<String>(
        items: const [
          BrutalTabItem(value: 'out', label: 'Keluar'),
          BrutalTabItem(value: 'in', label: 'Masuk'),
        ],
        value: value,
        onChanged: (v) => setState(() => value = v),
      ),
    )));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(value, 'in');
    expect(tester.getSize(find.text('Masuk').hitTestable()).height, greaterThan(0));
  });

  testWidgets('BrutalToggle membalik nilai', (tester) async {
    bool? got;
    await tester.pumpWidget(_wrap(BrutalToggle(
      value: false,
      semanticLabel: 'Buka pakai sidik jari',
      onChanged: (v) => got = v,
    )));
    expect(tester.getSize(find.byType(BrutalToggle)).height, greaterThanOrEqualTo(44));
    await tester.tap(find.byType(BrutalToggle));
    expect(got, isTrue);
  });

  testWidgets('BrutalProgress tampil polos & bergaris', (tester) async {
    await tester.pumpWidget(_wrap(const Column(children: [
      BrutalProgress(value: 0.5),
      BrutalProgress(value: 1.4, tone: BrutalProgressTone.danger),
      BrutalProgress(value: 0.82, tone: BrutalProgressTone.warning, striped: true),
    ])));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalProgress), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('BrutalTextField menampilkan label & menerima input', (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(_wrap(BrutalTextField(label: 'Nama panggilan', hint: 'Ipin', controller: c)));
    expect(find.text('Nama panggilan'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Budi');
    expect(c.text, 'Budi');
  });

  testWidgets('Keypad nominal & PIN', (tester) async {
    final pressed = <String>[];
    var del = 0;
    await tester.pumpWidget(_wrap(Keypad(onDigits: pressed.add, onBackspace: () => del++)));
    await tester.tap(find.text('7'));
    await tester.tap(find.text('000'));
    await tester.tap(find.bySemanticsLabel('Hapus'));
    expect(pressed, ['7', '000']);
    expect(del, 1);

    var bio = 0;
    await tester.pumpWidget(_wrap(Keypad(
      mode: KeypadMode.pin,
      onDigits: pressed.add,
      onBackspace: () {},
      onBiometric: () => bio++,
    )));
    expect(find.text('000'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Buka pakai sidik jari'));
    expect(bio, 1);
  });

  testWidgets('SpeechBubble menampilkan teks', (tester) async {
    await tester.pumpWidget(_wrap(const SpeechBubble(text: 'Halo! Aku Dompi')));
    expect(find.text('Halo! Aku Dompi'), findsOneWidget);
  });

  testWidgets('BrutalBottomNav: slot & tombol tengah', (tester) async {
    int? tapped;
    var add = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        extendBody: true,
        bottomNavigationBar: BrutalBottomNav(
          currentIndex: 0,
          onTap: (i) => tapped = i,
          onAdd: () => add++,
        ),
      ),
    ));
    await tester.tap(find.text('Statistik'));
    expect(tapped, 1);
    await tester.tap(find.byTooltip('Catat transaksi'));
    expect(add, 1);
    expect(find.bySemanticsLabel('Akun'), findsOneWidget);
  });
}
