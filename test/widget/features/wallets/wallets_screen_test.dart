import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'wallets_test_utils.dart';

void main() {
  testWidgets('daftar dompet aktif + total saldo di header', (tester) async {
    await pumpWallets(tester, seed: seedWallets);
    expect(tester.takeException(), isNull);
    expect(find.text('Dompet'), findsOneWidget);
    expect(find.text('Rp 3.450.000'), findsOneWidget); // chip total
    expect(find.byType(WalletCard), findsNWidgets(4));
    for (final name in ['Cash', 'BCA', 'GoPay', 'Dana']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Rp 2.800.000'), findsOneWidget);
    expect(find.text('Rp 650.000'), findsOneWidget);
    expect(find.text('Bank'), findsOneWidget);
    expect(find.text('E-wallet'), findsNWidgets(2));
    expect(find.text('Tunai'), findsOneWidget);
    // Kartu pertama terpilih sesuai desain: aksi + tautan atur tampil sekali.
    expect(tester.widget<WalletCard>(find.byType(WalletCard).first).selected, isTrue);
    expect(find.text('Top up'), findsOneWidget);
    expect(find.text('Atur dompet'), findsOneWidget);
    expect(find.text('Tambah dompet'), findsOneWidget);
  });

  testWidgets('tap kartu memindah pilihan, tap lagi menutup aksinya', (tester) async {
    await pumpWallets(tester, seed: seedWallets);
    await tapVisible(tester, find.text('BCA'));
    final cards = tester.widgetList<WalletCard>(find.byType(WalletCard)).toList();
    expect(cards.where((c) => c.selected).single.name, 'BCA');
    expect(find.text('Top up'), findsOneWidget);
    await tapVisible(tester, find.text('BCA'));
    expect(tester.widgetList<WalletCard>(find.byType(WalletCard)).any((c) => c.selected), isFalse);
    expect(find.text('Top up'), findsNothing);
    expect(find.text('Atur dompet'), findsNothing);
  });

  testWidgets('sembunyikan saldo: total & saldo kartu disamarkan', (tester) async {
    await pumpWallets(tester, seed: (c) async {
      await seedWallets(c);
      await c.read(settingsRepositoryProvider).setBool(SettingKeys.hideBalance, true);
    });
    expect(visibleAmounts(tester), isEmpty);
    expect(find.text(hiddenRupiah), findsNWidgets(5)); // chip total + 4 kartu
  });

  testWidgets('tambah dompet: nama, jenis, saldo awal, warna', (tester) async {
    final c = await pumpWallets(tester, seed: seedWallets);
    await tapVisible(tester, find.text('Tambah dompet'));
    expect(find.byType(BrutalSheet), findsOneWidget);
    await tester.enterText(fieldOf('Nama dompet'), 'Celengan');
    await tester.tap(find.descendant(of: find.byType(BrutalSheet), matching: find.text('Bank')));
    await tester.enterText(fieldOf('Saldo awal'), '150000');
    await tester.pump();
    expect(find.text('Jadi Rp 150.000'), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Warna Pink'));
    await tapVisible(tester, find.text('Simpan'));

    expect(find.byType(BrutalSheet), findsNothing);
    final added = (await allWallets(c)).singleWhere((w) => w.name == 'Celengan');
    expect(added.kind, WalletKind.bank);
    expect(added.initialBalance, 150000);
    expect(added.color, colorToHex(AppColors.pink));
    expect(find.text('Celengan'), findsOneWidget);
    expect(find.text('Rp 3.600.000'), findsOneWidget); // total ikut naik
    // Dompet baru langsung terpilih.
    expect(tester.widgetList<WalletCard>(find.byType(WalletCard)).singleWhere((w) => w.selected).name, 'Celengan');
  });

  testWidgets('validasi nama: wajib & unik (tanpa beda huruf besar)', (tester) async {
    final c = await pumpWallets(tester);
    await tapVisible(tester, find.text('Tambah dompet'));
    await tapVisible(tester, find.text('Simpan'));
    expect(find.text('Nama dompet belum diisi.'), findsOneWidget);
    await tester.enterText(fieldOf('Nama dompet'), '  bca ');
    await tapVisible(tester, find.text('Simpan'));
    expect(find.text('Nama ini udah dipakai dompet lain.'), findsOneWidget);
    expect(find.byType(BrutalSheet), findsOneWidget);
    expect((await allWallets(c)).length, 4);
  });

  testWidgets('ubah dompet lewat "Atur dompet"', (tester) async {
    final c = await pumpWallets(tester, seed: seedWallets);
    await tapVisible(tester, find.text('BCA'));
    await tapVisible(tester, find.bySemanticsLabel('Atur dompet BCA'));
    expect(find.text('Ubah dompet'), findsOneWidget);
    expect(tester.widget<TextField>(fieldOf('Nama dompet')).controller!.text, 'BCA');
    // Nama sendiri boleh tetap; ganti nama + saldo awal.
    await tester.enterText(fieldOf('Nama dompet'), 'BCA Utama');
    await tester.enterText(fieldOf('Saldo awal'), '100000');
    await tapVisible(tester, find.text('Simpan'));
    final bca = (await allWallets(c)).singleWhere((w) => w.id == bcaId);
    expect(bca.name, 'BCA Utama');
    expect(bca.initialBalance, 100000);
    expect(find.text('BCA Utama'), findsOneWidget);
    expect(find.text('Rp 2.900.000'), findsOneWidget);
  });

  testWidgets('arsipkan lalu buka arsip', (tester) async {
    final c = await pumpWallets(tester, seed: seedWallets);
    await tapVisible(tester, find.text('BCA'));
    await tapVisible(tester, find.text('Atur dompet'));
    await tapVisible(tester, find.text('Arsipkan dompet'));
    expect((await allWallets(c)).singleWhere((w) => w.id == bcaId).archived, isTrue);
    expect(find.byType(WalletCard), findsNWidgets(3));
    expect(find.text('Rp 650.000'), findsNWidgets(2)); // total = GoPay saja
    expect(find.text('Diarsipkan (1)'), findsOneWidget);
    // Tertutup dulu; buka bagiannya.
    expect(find.text('Buka arsip'), findsNothing);
    await tapVisible(tester, find.text('Diarsipkan (1)'));
    expect(find.text('Rp 2.800.000'), findsOneWidget);
    await tapVisible(tester, find.text('Buka arsip'));
    expect((await allWallets(c)).singleWhere((w) => w.id == bcaId).archived, isFalse);
    expect(find.byType(WalletCard), findsNWidgets(4));
    expect(find.textContaining('Diarsipkan'), findsNothing);
    expect(find.text('Rp 3.450.000'), findsOneWidget);
  });

  testWidgets('hapus dompet bertransaksi diblok → tawarkan arsip', (tester) async {
    final c = await pumpWallets(tester, seed: seedWallets);
    await tapVisible(tester, find.text('BCA'));
    await tapVisible(tester, find.text('Atur dompet'));
    await tapVisible(tester, find.text('Hapus dompet'));
    expect(find.text('Belum bisa dihapus'), findsOneWidget);
    expect(find.text(const WalletInUseException().message), findsOneWidget);
    await tapVisible(tester, find.text('Arsipkan aja'));
    final bca = (await allWallets(c)).singleWhere((w) => w.id == bcaId);
    expect(bca.archived, isTrue);
    expect(find.byType(BrutalSheet), findsNothing);

    // Dari arsip: tombol hapus tetap ditolak, dompet tetap ada.
    await tapVisible(tester, find.text('Diarsipkan (1)'));
    await tapVisible(tester, find.bySemanticsLabel('Hapus BCA'));
    expect((await allWallets(c)).any((w) => w.id == bcaId), isTrue);
    expect(find.textContaining('tetap disimpan di arsip'), findsOneWidget);
  });

  testWidgets('hapus dompet tanpa transaksi setelah konfirmasi', (tester) async {
    final c = await pumpWallets(tester, seed: seedWallets);
    await tapVisible(tester, find.text('Dana'));
    await tapVisible(tester, find.text('Atur dompet'));
    await tapVisible(tester, find.text('Hapus dompet'));
    expect(find.text('Hapus Dana?'), findsOneWidget);
    await tapVisible(tester, find.text('Batal'));
    expect((await allWallets(c)).any((w) => w.id == danaId), isTrue);
    await tapVisible(tester, find.text('Hapus dompet'));
    await tapVisible(tester, find.text('Ya, hapus'));
    expect((await allWallets(c)).any((w) => w.id == danaId), isFalse);
    expect(find.byType(WalletCard), findsNWidgets(3));
    expect(find.text('Dompet Dana dihapus.'), findsOneWidget);
  });

  testWidgets('aksi kartu mendorong URL yang benar', (tester) async {
    final router = await pumpWalletsRouted(tester, seed: seedWallets);
    await tapVisible(tester, find.text('GoPay'));

    await tapVisible(tester, find.text('Top up'));
    expect(find.text('URL /add?type=income&wallet=$gopayId'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tapVisible(tester, find.text('Transfer'));
    expect(find.text('URL /add?type=transfer&from=$gopayId'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tapVisible(tester, find.text('Riwayat'));
    expect(find.text('URL /history?wallet=$gopayId'), findsOneWidget);
  });

  testWidgets('dompet kosong: Dompi mengajak tambah dompet', (tester) async {
    await pumpWallets(tester, seed: (c) async {
      for (final id in [cashId, bcaId, gopayId, danaId]) {
        await c.read(walletRepositoryProvider).setArchived(id, true);
      }
    });
    expect(find.byType(WalletCard), findsNothing);
    expect(find.textContaining('Belum ada dompet aktif'), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.text('Diarsipkan (4)'), findsOneWidget);
  });

  for (final size in const [Size(390, 844), Size(320, 640)]) {
    testWidgets('tanpa overflow & tanpa tombol bersarang di ${size.width.toInt()}×${size.height.toInt()}',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpWallets(tester, size: size, seed: (c) async {
        await seedWallets(c);
        await c.read(walletRepositoryProvider).add(
            name: 'Tabungan darurat liburan akhir tahun ya', kind: WalletKind.bank, initialBalance: 99999999999);
        await c.read(walletRepositoryProvider).setArchived(danaId, true);
      });
      expect(tester.takeException(), isNull);
      expectMinTouch(tester, find.bySemanticsLabel('Atur dompet Cash'));
      expectNoNestedButtons(tester);
      await tapVisible(tester, find.text('Diarsipkan (1)'));
      expect(tester.takeException(), isNull);
      expectNoNestedButtons(tester);
      expectMinTouch(tester, find.bySemanticsLabel('Hapus Dana'));

      await tapVisible(tester, find.text('Tambah dompet'));
      expect(tester.takeException(), isNull);
      expectNoNestedButtons(tester);
      for (final c in AppPalette.pastel) {
        expectMinTouch(tester, find.bySemanticsLabel('Warna ${paletteColorName(c)}'));
      }
      handle.dispose();
    });
  }
}
