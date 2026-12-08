import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// Aksi tap harus sampai ke TalkBack/VoiceOver di semua komponen interaktif,
/// dan hilang saat komponen nonaktif.
void main() {
  Matcher tappable(String label) => containsSemantics(label: label, hasTapAction: true);
  Matcher notTappable(String label) => containsSemantics(label: label, hasTapAction: false);

  group('BrutalPressable', () {
    testWidgets('aktif punya aksi tap & tap semantik memanggil onPressed', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(BrutalPressable(
        onPressed: () => taps++,
        semanticLabel: 'Ubin',
        child: const Text('Ubin'),
      )));
      expect(tester.getSemantics(find.byType(BrutalPressable)), tappable('Ubin'));
      tester.semantics.tap(find.semantics.byLabel('Ubin'));
      await tester.pump();
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('tanpa semanticLabel tetap punya aksi tap', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(BrutalPressable(onPressed: () => taps++, child: const Text('Isi'))));
      expect(tester.getSemantics(find.byType(BrutalPressable)), tappable('Isi'));
      tester.semantics.tap(find.semantics.byLabel('Isi'));
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('nonaktif tanpa aksi tap', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const BrutalPressable(onPressed: null, semanticLabel: 'Mati', child: Text('Mati'))));
      expect(tester.getSemantics(find.byType(BrutalPressable)), notTappable('Mati'));
      handle.dispose();
    });
  });

  group('BrutalButton', () {
    testWidgets('aktif bisa di-tap lewat semantik, nonaktif tidak', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(Column(mainAxisSize: MainAxisSize.min, children: [
        BrutalButton(label: 'Simpan', onPressed: () => taps++),
        const BrutalButton(label: 'Batal', onPressed: null),
      ])));
      expect(tester.getSemantics(find.bySemanticsLabel('Simpan')), tappable('Simpan'));
      expect(tester.getSemantics(find.bySemanticsLabel('Batal')), notTappable('Batal'));
      tester.semantics.tap(find.semantics.byLabel('Simpan'));
      expect(taps, 1);
      handle.dispose();
    });
  });

  group('BrutalIconButton', () {
    testWidgets('aksi tap ada saat aktif, hilang saat nonaktif', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(Row(mainAxisSize: MainAxisSize.min, children: [
        BrutalIconButton(icon: const BrutalIcon(BrutalIcons.back), label: 'Kembali', onPressed: () => taps++),
        const BrutalIconButton(icon: BrutalIcon(BrutalIcons.eye), label: 'Lihat', onPressed: null),
      ])));
      expect(tester.getSemantics(find.bySemanticsLabel('Kembali')), tappable('Kembali'));
      expect(tester.getSemantics(find.bySemanticsLabel('Lihat')), notTappable('Lihat'));
      tester.semantics.tap(find.semantics.byLabel('Kembali'));
      expect(taps, 1);
      handle.dispose();
    });
  });

  group('BrutalChip filter', () {
    testWidgets('chip filter punya aksi tap, badge statis tidak', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(wrap(Row(mainAxisSize: MainAxisSize.min, children: [
        BrutalChip(label: 'Semua', onTap: () => taps++),
        const BrutalChip(label: 'AMAN'),
      ])));
      expect(tester.getSemantics(find.bySemanticsLabel('Semua')), tappable('Semua'));
      expect(tester.getSemantics(find.bySemanticsLabel('AMAN')), containsSemantics(hasTapAction: false));
      tester.semantics.tap(find.semantics.byLabel('Semua'));
      expect(taps, 1);
      handle.dispose();
    });
  });

  group('Keypad', () {
    testWidgets('tombol angka, hapus, sidik jari bisa di-tap lewat semantik', (tester) async {
      final handle = tester.ensureSemantics();
      final pressed = <String>[];
      var del = 0;
      var bio = 0;
      await tester.pumpWidget(wrap(Keypad(
        mode: KeypadMode.pin,
        onDigits: pressed.add,
        onBackspace: () => del++,
        onBiometric: () => bio++,
      )));
      for (final label in ['1', '0', 'Hapus', 'Buka pakai sidik jari']) {
        expect(tester.getSemantics(find.bySemanticsLabel(label)), tappable(label));
      }
      tester.semantics.tap(find.semantics.byLabel('7'));
      tester.semantics.tap(find.semantics.byLabel('Hapus'));
      tester.semantics.tap(find.semantics.byLabel('Buka pakai sidik jari'));
      expect(pressed, ['7']);
      expect(del, 1);
      expect(bio, 1);
      handle.dispose();
    });
  });

  group('BrutalToggle', () {
    testWidgets('aktif: tap semantik membalik nilai', (tester) async {
      final handle = tester.ensureSemantics();
      bool? got;
      await tester.pumpWidget(wrap(BrutalToggle(value: false, semanticLabel: 'Pengingat', onChanged: (v) => got = v)));
      expect(tester.getSemantics(find.byType(BrutalToggle)), tappable('Pengingat'));
      tester.semantics.tap(find.semantics.byLabel('Pengingat'));
      expect(got, isTrue);
      handle.dispose();
    });

    testWidgets('nonaktif tanpa aksi tap', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const BrutalToggle(value: true, semanticLabel: 'Kunci', onChanged: null)));
      expect(tester.getSemantics(find.byType(BrutalToggle)), notTappable('Kunci'));
      handle.dispose();
    });
  });

  group('BrutalTabs', () {
    testWidgets('tiap sel punya aksi tap & tap semantik mengganti nilai', (tester) async {
      final handle = tester.ensureSemantics();
      String? got;
      await tester.pumpWidget(wrap(BrutalTabs<String>(
        items: const [
          BrutalTabItem(value: 'out', label: 'Keluar'),
          BrutalTabItem(value: 'in', label: 'Masuk'),
        ],
        value: 'out',
        onChanged: (v) => got = v,
      )));
      expect(tester.getSemantics(find.bySemanticsLabel('Keluar')), tappable('Keluar'));
      expect(tester.getSemantics(find.bySemanticsLabel('Masuk')), tappable('Masuk'));
      tester.semantics.tap(find.semantics.byLabel('Masuk'));
      expect(got, 'in');
      handle.dispose();
    });
  });

  group('BrutalBottomNav', () {
    testWidgets('slot & tombol tengah bisa di-tap lewat semantik', (tester) async {
      final handle = tester.ensureSemantics();
      int? tapped;
      var add = 0;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          extendBody: true,
          bottomNavigationBar: BrutalBottomNav(currentIndex: 0, onTap: (i) => tapped = i, onAdd: () => add++),
        ),
      ));
      for (final label in ['Beranda', 'Statistik', 'Target', 'Akun', 'Catat transaksi']) {
        expect(tester.getSemantics(find.bySemanticsLabel(label)), tappable(label));
      }
      tester.semantics.tap(find.semantics.byLabel('Target'));
      expect(tapped, 2);
      tester.semantics.tap(find.semantics.byLabel('Catat transaksi'));
      expect(add, 1);
      handle.dispose();
    });
  });
}
