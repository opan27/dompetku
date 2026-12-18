// Aturan murni scan struk: total, alokasi + pembulatan, normalisasi nama,
// kamus kata kunci, tebakan dompet dari metode bayar.
import 'dart:math';

import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/receipt_rules.dart';
import 'package:flutter_test/flutter_test.dart';

ReceiptItemDraft item(String name, int lineTotal,
        {int? cat, String? person, bool included = true}) =>
    ReceiptItemDraft(
        name: name,
        unitPrice: lineTotal,
        categoryId: cat,
        personName: person,
        included: included);

int sum(List<ReceiptBucket> b) => b.fold(0, (a, x) => a + x.amount);

void main() {
  group('computeReceiptTotals', () {
    test('items − diskon + pajak + penyesuaian', () {
      final t = computeReceiptTotals(
          lineTotals: [27400, 40400, 10000], discount: 2000, tax: 500);
      expect(t.itemsTotal, 77800);
      expect(t.computed, 76300);
      expect(t.totalRecorded, 76300);
      expect(t.differenceFrom(75800), -500);
      expect(t.differenceFrom(null), 0);
    });

    test('pajak sudah termasuk tidak dihitung', () {
      final t = computeReceiptTotals(
          lineTotals: [11000], tax: 1000, taxIncluded: true);
      expect(t.tax, 0);
      expect(t.totalRecorded, 11000);
    });

    test('"Pakai total struk" = adjustment = selisih', () {
      final t = computeReceiptTotals(lineTotals: [10000, 5000]);
      final adj = t.differenceFrom(15300);
      final fixed =
          computeReceiptTotals(lineTotals: [10000, 5000], adjustment: adj);
      expect(fixed.totalRecorded, 15300);
      expect(fixed.differenceFrom(15300), adj); // dibanding computed
    });

    test('draft.totals hanya menghitung item tercentang', () {
      final d = ReceiptDraft(
        purchasedAt: DateTime(2026),
        walletId: 1,
        items: [item('a', 1000), item('b', 500, included: false)],
        discount: 100,
      );
      expect(d.totals.itemsTotal, 1000);
      expect(d.totals.totalRecorded, 900);
    });
  });

  group('roundDiv (terdekat, setengah menjauhi nol)', () {
    test('kasus', () {
      expect(roundDiv(5, 2), 3);
      expect(roundDiv(-5, 2), -3);
      expect(roundDiv(4, 3), 1);
      expect(roundDiv(5, 3), 2);
      expect(roundDiv(-4, 3), -1);
      expect(roundDiv(-5, 3), -2);
      expect(roundDiv(0, 7), 0);
    });
  });

  group('allocateReceipt', () {
    test('Q45-1b base minus → assert', () {
      expect(
          () => allocateReceipt(items: [
                ReceiptItemDraft(
                    name: 'x', unitPrice: -100, lineTotal: -100, categoryId: 1),
              ]),
          throwsA(isA<AssertionError>()));
    });

    test('contoh desain 14: 26.696 / 39.361 / 9.743 = 75.800', () {
      final buckets = allocateReceipt(items: [
        item('Susu UHT', 12900, cat: 1),
        item('Roti tawar', 14500, cat: 1),
        item('Sabun cair', 25400, cat: 2),
        item('Tisu', 15000, cat: 2),
        item('Kopi botol', 10000, person: 'Andi'),
      ], discount: 2000);
      expect(
          buckets.map((b) => (b.categoryId, b.personName, b.base, b.amount)), [
        (1, null, 27400, 26696),
        (2, null, 40400, 39361),
        (null, 'Andi', 10000, 9743),
      ]);
      expect(sum(buckets), 75800);
      expect(buckets[0].itemNames, ['Susu UHT', 'Roti tawar']);
      expect(buckets[2].isDebt, isTrue);
    });

    test('tanpa diskon/pajak: amount = base', () {
      final b = allocateReceipt(
          items: [item('a', 1000, cat: 1), item('b', 2000, cat: 2)]);
      expect(b.map((x) => x.amount), [1000, 2000]);
    });

    test('sisa pembulatan +1 masuk bucket terbesar', () {
      // 3 bucket sama 1000, diskon 1 → masing-masing −0,33 → 0; sisa −1.
      final b = allocateReceipt(items: [
        item('a', 1000, cat: 1),
        item('b', 1000, cat: 2),
        item('c', 1000, cat: 3),
      ], discount: 1);
      expect(b.map((x) => x.amount), [999, 1000, 1000]);
      expect(sum(b), 2999);
    });

    test('sisa pembulatan −1 (pajak) masuk bucket terbesar', () {
      // 3 bucket 1000, pajak 2 → masing-masing +0,67 → +1 = 3; sisa −1.
      final b = allocateReceipt(items: [
        item('a', 1000, cat: 1),
        item('b', 1000, cat: 2),
        item('c', 1000, cat: 3),
      ], tax: 2);
      expect(b.map((x) => x.amount), [1000, 1001, 1001]);
      expect(sum(b), 3002);
    });

    test('sisa ±n dengan banyak bucket kecil', () {
      // 7 bucket 100 + 1 bucket 1000; pajak 50 → banyak pecahan .5.
      final items = [
        for (var i = 0; i < 7; i++) item('x$i', 100, cat: i + 1),
        item('besar', 1000, cat: 99),
      ];
      final b = allocateReceipt(items: items, tax: 50);
      expect(sum(b), 1750);
      // Bucket kecil: 50×100/1700 = 2,94 → 3.
      expect(b.take(7).every((x) => x.amount == 103), isTrue);
      expect(b.last.amount, 1750 - 7 * 103);
    });

    test('adjustment positif & negatif', () {
      final plus = allocateReceipt(
          items: [item('a', 3000, cat: 1), item('b', 7000, cat: 2)],
          adjustment: 3);
      expect(plus.map((x) => x.amount), [3001, 7002]);
      final minus = allocateReceipt(
          items: [item('a', 3000, cat: 1), item('b', 7000, cat: 2)],
          adjustment: -3);
      expect(minus.map((x) => x.amount), [2999, 6998]);
    });

    test('pajak + service resto dibagi proporsional', () {
      final b = allocateReceipt(items: [
        item('Nasi goreng', 35000, cat: 1),
        item('Es teh', 8000, cat: 1),
        item('Ayam bakar', 42000, person: 'Sari'),
      ], tax: 9350); // PPN 11% 9.350
      expect(sum(b), 94350);
      expect(b.map((x) => x.amount), [47730, 46620]);
    });

    test('pajak sudah termasuk diabaikan', () {
      final b = allocateReceipt(
          items: [item('a', 11000, cat: 1)], tax: 1000, taxIncluded: true);
      expect(b.single.amount, 11000);
    });

    test('hanya bucket orang (semua item untuk orang lain)', () {
      final b = allocateReceipt(items: [
        item('a', 5000, person: 'Andi'),
        item('b', 3000, person: ' andi '),
        item('c', 2000, person: 'Budi'),
      ], discount: 1000);
      expect(b.map((x) => (x.personName, x.base, x.amount)),
          [('Andi', 8000, 7200), ('Budi', 2000, 1800)]);
      expect(b.every((x) => x.isDebt), isTrue);
    });

    test('kategori item orang tidak memecah piutang', () {
      final b = allocateReceipt(items: [
        item('a', 5000, cat: 1, person: 'Andi'),
        item('b', 3000, cat: 2, person: 'Andi'),
      ]);
      expect(b.single.amount, 8000);
      expect(b.single.categoryId, isNull);
    });

    test('item tidak dicentang diabaikan; semua tidak dicentang → kosong', () {
      final b = allocateReceipt(items: [
        item('a', 5000, cat: 1),
        item('b', 3000, cat: 2, included: false),
      ], discount: 500);
      expect(b.single.amount, 4500);
      expect(allocateReceipt(items: [item('x', 1, cat: 1, included: false)]),
          isEmpty);
    });

    test('bucket bernilai 0 tidak dibuat, jumlah tetap pas', () {
      final b = allocateReceipt(items: [
        item('gratis', 0, cat: 1),
        item('a', 5000, cat: 2),
      ]);
      expect(b.single.categoryId, 2);
      expect(sum(b), 5000);
    });

    test('Σ selalu == totalRecorded (acak)', () {
      final rnd = Random(45);
      for (var round = 0; round < 500; round++) {
        final n = 1 + rnd.nextInt(8);
        final items = [
          for (var i = 0; i < n; i++)
            item('i$i', 1 + rnd.nextInt(200000),
                cat: rnd.nextInt(4),
                person: rnd.nextInt(5) == 0 ? 'P${rnd.nextInt(2)}' : null),
        ];
        final itemsTotal = items.fold(0, (a, x) => a + x.lineTotal);
        final discount = rnd.nextInt(itemsTotal ~/ 2 + 1);
        final tax = rnd.nextInt(20000);
        final adjustment = rnd.nextInt(2001) - 1000;
        final total = computeReceiptTotals(
                lineTotals: items.map((x) => x.lineTotal),
                discount: discount,
                tax: tax,
                adjustment: adjustment)
            .totalRecorded;
        if (total <= 0) continue;
        final b = allocateReceipt(
            items: items, discount: discount, tax: tax, adjustment: adjustment);
        expect(sum(b), total, reason: 'putaran $round');
        expect(b.every((x) => x.amount > 0), isTrue);
      }
    });
  });

  group('normalizeItemName', () {
    test('huruf kecil, buang angka+satuan, tanda baca, spasi ganda', () {
      expect(normalizeItemName('SUSU UHT 250ML'), 'susu uht');
      expect(normalizeItemName('Indomie Goreng  85 gr'), 'indomie goreng');
      expect(normalizeItemName('Gula Pasir 1 KG'), 'gula pasir');
      expect(normalizeItemName('Aqua 1.5L'), 'aqua');
      expect(normalizeItemName('Tisu Paseo (10 pcs)'), 'tisu paseo');
      expect(normalizeItemName('Telur 2x'), 'telur');
      expect(
          normalizeItemName('Roti-Tawar, Sari Roti!'), 'roti tawar sari roti');
      expect(normalizeItemName('  '), '');
    });
  });

  group('kamus kata kunci', () {
    Category cat(int id, String name) => Category(
        id: id,
        name: name,
        type: TxType.expense,
        icon: 'x',
        color: '#FFF',
        sortOrder: id);
    final cats = [
      cat(1, 'Makan'),
      cat(2, 'Transport'),
      cat(6, 'Belanja'),
      cat(9, 'kebutuhan RUMAH'),
    ];

    test('makanan/minuman → Makan', () {
      for (final n in [
        'SUSU UHT 250ML',
        'Roti Tawar',
        'Mie Goreng',
        'MI INSTAN',
        'Teh Botol',
        'Kopi Kapal Api',
        'Air Mineral 600ml',
        'Snack Kentang',
        'Indomie Soto',
      ]) {
        expect(matchCategoryByKeyword(n, cats), 1, reason: n);
      }
    });

    test('kebutuhan rumah (cocok tanpa beda huruf besar/kecil)', () {
      for (final n in [
        'Sabun Mandi',
        'TISU WAJAH',
        'Deterjen Rinso 800gr',
        'Pasta Gigi Pepsodent',
        'Shampo Sachet',
      ]) {
        expect(matchCategoryByKeyword(n, cats), 9, reason: n);
      }
    });

    test('kandidat berikutnya dipakai bila kategori pertama tidak ada', () {
      final noRumah = cats.where((c) => c.id != 9).toList();
      expect(matchCategoryByKeyword('Sabun Mandi', noRumah), 6);
      expect(matchCategoryByKeyword('Pertalite', cats), 2);
    });

    test('kata utuh & kata kunci terpanjang menang', () {
      expect(keywordCategoryNames('kopi susu gula aren').first, 'Nongkrong');
      expect(keywordCategoryNames('Mikrofon'), isEmpty); // bukan "mi"
      expect(keywordCategoryNames('xyz 123'), isEmpty);
      expect(matchCategoryByKeyword('Barang aneh', cats), isNull);
    });
  });

  group('matchWalletForPayment', () {
    Wallet w(int id, String name, WalletKind kind, {bool archived = false}) =>
        Wallet(
            id: id,
            name: name,
            kind: kind,
            initialBalance: 0,
            color: '#FFF',
            archived: archived);
    final wallets = [
      w(1, 'BCA', WalletKind.bank),
      w(2, 'Dompet Cash', WalletKind.cash),
      w(3, 'GoPay', WalletKind.ewallet),
      w(4, 'Dana', WalletKind.ewallet),
      w(5, 'Shopee Pay', WalletKind.ewallet),
      w(6, 'BRImo', WalletKind.bank),
      w(7, 'Mandiri Lama', WalletKind.bank, archived: true),
      w(8, 'Danamon', WalletKind.bank),
    ];

    test('TUNAI → dompet cash aktif pertama', () {
      expect(matchWalletForPayment('TUNAI', wallets), 2);
      expect(matchWalletForPayment('cash', wallets), 2);
    });

    test('nama bank/e-wallet → dompet yang namanya mengandung', () {
      expect(matchWalletForPayment('BCA', wallets), 1);
      expect(matchWalletForPayment('DEBIT BCA', wallets), 1);
      expect(matchWalletForPayment('GOPAY', wallets), 3);
      expect(matchWalletForPayment('DANA', wallets), 4);
      expect(matchWalletForPayment('DANAMON', wallets), 8);
      expect(matchWalletForPayment('SHOPEEPAY', wallets), 5);
      expect(matchWalletForPayment('BRI', wallets), 6);
    });

    test('DEBIT/QRIS/tak cocok/null → default, lalu dompet aktif pertama', () {
      expect(matchWalletForPayment('QRIS', wallets), 1);
      expect(matchWalletForPayment('DEBIT', wallets, defaultWalletId: 3), 3);
      expect(matchWalletForPayment('OVO', wallets, defaultWalletId: 4), 4);
      expect(matchWalletForPayment(null, wallets), 1);
      // Dompet arsip tidak dipilih, termasuk sebagai default.
      expect(matchWalletForPayment('MANDIRI', wallets), 1);
      expect(matchWalletForPayment(null, wallets, defaultWalletId: 7), 1);
    });

    test('TUNAI tanpa dompet cash → default; tanpa dompet aktif → null', () {
      final noCash = wallets.where((x) => x.kind != WalletKind.cash).toList();
      expect(matchWalletForPayment('TUNAI', noCash), 1);
      expect(matchWalletForPayment('TUNAI', const []), isNull);
    });

    test('Q45-5 fallback lewati paylater, kecuali cuma itu yang aktif', () {
      final list = [
        w(1, 'Kredivo', WalletKind.paylater),
        w(2, 'Bank Lama', WalletKind.bank, archived: true),
        w(3, 'Jago', WalletKind.bank),
      ];
      expect(matchWalletForPayment('QRIS', list), 3);
      expect(matchWalletForPayment(null, list, defaultWalletId: 2), 3);
      expect(matchWalletForPayment('KREDIVO', list), 1);
      expect(matchWalletForPayment(null, list, defaultWalletId: 1), 1);
      expect(matchWalletForPayment(null, list.take(2).toList()), 1);
    });
  });
}
