// Aturan murni scan struk pintar (tanpa DB): total, alokasi per kategori
// + piutang, normalisasi nama item, kamus kata kunci kategori, dan tebakan
// dompet dari metode bayar. Semua nominal int rupiah.
import 'database.dart' show Category, Wallet, WalletKind;

// ─── Draft (dipakai UI Review Struk & repository) ────────────────────────

/// Satu baris item di layar Review Struk. Field sengaja bisa diubah (edit
/// inline); pakai [copy] bila perlu salinan.
class ReceiptItemDraft {
  ReceiptItemDraft({
    required this.name,
    this.qty = 1,
    required this.unitPrice,
    int? lineTotal,
    this.categoryId,
    this.personName,
    this.included = true,
    this.lowConfidence = false,
  }) : lineTotal = lineTotal ?? qty * unitPrice;

  String name;
  int qty;
  int unitPrice;

  /// Total baris (qty × harga − diskon item), yang dipakai menghitung.
  int lineTotal;
  int? categoryId;

  /// Null/kosong = untuk Saya; selain itu bagiannya jadi piutang.
  String? personName;
  bool included;
  bool lowConfidence;

  /// Nama orang yang sudah dirapikan; null = untuk Saya.
  String? get person {
    final p = personName?.trim();
    return (p == null || p.isEmpty) ? null : p;
  }

  ReceiptItemDraft copy() => ReceiptItemDraft(
        name: name,
        qty: qty,
        unitPrice: unitPrice,
        lineTotal: lineTotal,
        categoryId: categoryId,
        personName: personName,
        included: included,
        lowConfidence: lowConfidence,
      );
}

/// Data struk yang sedang direview/diubah.
///
/// Rumus (kontrak T-45): `itemsTotal = Σ lineTotal item tercentang`,
/// `computed = itemsTotal − discount + tax` (tax diabaikan bila
/// [taxIncluded]), `totalRecorded = computed + adjustment`. [adjustment]
/// diisi UI: `receiptTotal − computed` saat "Pakai total struk", 0 saat
/// "Pakai jumlah item".
class ReceiptDraft {
  ReceiptDraft({
    this.id,
    this.merchant = '',
    required this.purchasedAt,
    this.hasTime = true,
    required this.walletId,
    this.paymentMethod,
    required this.items,
    this.discount = 0,
    this.tax = 0,
    this.taxIncluded = false,
    this.receiptTotal,
    this.adjustment = 0,
    this.photoPath,
    this.rawText = '',
  });

  /// Id struk tersimpan (hasil `loadDraft`); null = struk baru.
  int? id;
  String merchant;
  DateTime purchasedAt;

  /// Jam di [purchasedAt] bermakna (terbaca/diisi). false = hanya tanggal,
  /// jam tidak ditampilkan.
  bool hasTime;
  int walletId;
  String? paymentMethod;
  List<ReceiptItemDraft> items;

  /// Diskon tingkat struk (≥ 0). Diskon per item sudah di lineTotal.
  int discount;

  /// Pajak/service (≥ 0).
  int tax;
  bool taxIncluded;

  /// TOTAL tertulis di struk; null jika tidak terbaca.
  int? receiptTotal;
  int adjustment;
  String? photoPath;
  String rawText;

  /// Ringkasan nominal dari isi draft saat ini.
  ReceiptTotals get totals => computeReceiptTotals(
        lineTotals: [
          for (final i in items)
            if (i.included) i.lineTotal
        ],
        discount: discount,
        tax: tax,
        taxIncluded: taxIncluded,
        adjustment: adjustment,
      );

  ReceiptDraft copy() => ReceiptDraft(
        id: id,
        merchant: merchant,
        purchasedAt: purchasedAt,
        hasTime: hasTime,
        walletId: walletId,
        paymentMethod: paymentMethod,
        items: [for (final i in items) i.copy()],
        discount: discount,
        tax: tax,
        taxIncluded: taxIncluded,
        receiptTotal: receiptTotal,
        adjustment: adjustment,
        photoPath: photoPath,
        rawText: rawText,
      );
}

// ─── Total ───────────────────────────────────────────────────────────────

class ReceiptTotals {
  const ReceiptTotals({
    required this.itemsTotal,
    required this.discount,
    required this.tax,
    required this.adjustment,
  });

  /// Σ lineTotal item tercentang.
  final int itemsTotal;
  final int discount;

  /// Pajak yang dihitung (0 bila sudah termasuk harga).
  final int tax;
  final int adjustment;

  /// itemsTotal − discount + tax.
  int get computed => itemsTotal - discount + tax;

  /// computed + adjustment = yang benar-benar dicatat.
  int get totalRecorded => computed + adjustment;

  /// Selisih TOTAL struk dengan hitungan item (`receiptTotal − computed`);
  /// 0 jika [receiptTotal] null. Bukan 0 → UI wajib minta user memilih.
  int differenceFrom(int? receiptTotal) =>
      receiptTotal == null ? 0 : receiptTotal - computed;

  @override
  bool operator ==(Object other) =>
      other is ReceiptTotals &&
      other.itemsTotal == itemsTotal &&
      other.discount == discount &&
      other.tax == tax &&
      other.adjustment == adjustment;

  @override
  int get hashCode => Object.hash(itemsTotal, discount, tax, adjustment);

  @override
  String toString() => 'ReceiptTotals(items: $itemsTotal, discount: '
      '$discount, tax: $tax, adjustment: $adjustment, '
      'recorded: $totalRecorded)';
}

/// Hitung total struk. [tax] diabaikan bila [taxIncluded].
ReceiptTotals computeReceiptTotals({
  required Iterable<int> lineTotals,
  int discount = 0,
  int tax = 0,
  bool taxIncluded = false,
  int adjustment = 0,
}) =>
    ReceiptTotals(
      itemsTotal: lineTotals.fold(0, (a, b) => a + b),
      discount: discount,
      tax: taxIncluded ? 0 : tax,
      adjustment: adjustment,
    );

// ─── Alokasi ─────────────────────────────────────────────────────────────

/// Satu kelompok hasil alokasi: per kategori (item untuk Saya → 1
/// transaksi pengeluaran) atau per orang (→ 1 piutang).
class ReceiptBucket {
  const ReceiptBucket({
    this.categoryId,
    this.personName,
    required this.base,
    required this.amount,
    required this.itemNames,
  });

  /// Kategori bucket "Saya"; null untuk bucket orang (atau item tanpa
  /// kategori — ditolak saat simpan).
  final int? categoryId;

  /// Nama orang untuk bucket piutang; null = bucket kategori.
  final String? personName;

  /// Σ lineTotal item di bucket ini (sebelum diskon/pajak).
  final int base;

  /// Nominal akhir setelah bagian diskon/pajak/penyesuaian.
  final int amount;
  final List<String> itemNames;

  bool get isDebt => personName != null;

  /// Salinan dengan nama orang lain (mis. nama yang sudah diganti di Utang).
  ReceiptBucket withPersonName(String name) => ReceiptBucket(
        categoryId: categoryId,
        personName: name,
        base: base,
        amount: amount,
        itemNames: itemNames,
      );

  @override
  String toString() => 'ReceiptBucket(${personName ?? 'cat:$categoryId'}, '
      'base: $base, amount: $amount)';
}

/// Bagi item tercentang ke bucket lalu sebar `(−discount + tax +
/// adjustment)` proporsional terhadap base tiap bucket, dibulatkan ke
/// rupiah terdekat (setengah menjauhi nol). Sisa pembulatan masuk bucket
/// dengan base terbesar (seri → yang muncul duluan). Σ amount ==
/// totalRecorded, selalu.
///
/// Urutan bucket = urutan kemunculan item. Nama orang dikelompokkan tanpa
/// beda huruf besar/kecil (ejaan pertama dipakai). Bucket bernilai ≤ 0
/// tidak dikembalikan; bila ada yang negatif (kasus ekstrem), nilainya
/// dipindah ke bucket terbesar supaya jumlah tetap pas.
List<ReceiptBucket> allocateReceipt({
  required Iterable<ReceiptItemDraft> items,
  int discount = 0,
  int tax = 0,
  bool taxIncluded = false,
  int adjustment = 0,
}) {
  final keys = <String>[];
  final bases = <String, int>{};
  final names = <String, List<String>>{};
  final cats = <String, int?>{};
  final persons = <String, String?>{};
  for (final item in items) {
    if (!item.included) continue;
    final person = item.person;
    final key =
        person != null ? 'p:${person.toLowerCase()}' : 'c:${item.categoryId}';
    if (!bases.containsKey(key)) {
      keys.add(key);
      bases[key] = 0;
      names[key] = [];
      cats[key] = person == null ? item.categoryId : null;
      persons[key] = person;
    }
    bases[key] = bases[key]! + item.lineTotal;
    names[key]!.add(item.name.trim());
  }
  if (keys.isEmpty) return const [];
  // Harga minus ditolak validasi simpan; pembagian proporsional butuh base ≥ 0.
  assert(bases.values.every((b) => b >= 0), 'base bucket tidak boleh minus');

  final itemsTotal = bases.values.fold<int>(0, (a, b) => a + b);
  final delta = -discount + (taxIncluded ? 0 : tax) + adjustment;
  final target = itemsTotal + delta;

  // Bucket terbesar (seri → pertama).
  var largest = 0;
  for (var i = 1; i < keys.length; i++) {
    if (bases[keys[i]]! > bases[keys[largest]]!) largest = i;
  }

  final amounts = <int>[
    for (final k in keys)
      bases[k]! +
          (itemsTotal == 0 ? 0 : roundDiv(delta * bases[k]!, itemsTotal))
  ];
  // Sisa pembulatan (atau seluruh delta bila semua base 0).
  final rest = target - amounts.fold<int>(0, (a, b) => a + b);
  amounts[largest] += rest;
  // Bucket negatif dilebur ke bucket terbesar.
  for (var i = 0; i < amounts.length; i++) {
    if (i != largest && amounts[i] < 0) {
      amounts[largest] += amounts[i];
      amounts[i] = 0;
    }
  }

  return [
    for (var i = 0; i < keys.length; i++)
      if (amounts[i] > 0)
        ReceiptBucket(
          categoryId: cats[keys[i]],
          personName: persons[keys[i]],
          base: bases[keys[i]]!,
          amount: amounts[i],
          itemNames: List.unmodifiable(names[keys[i]]!),
        )
  ];
}

/// Pembagian int dibulatkan ke terdekat, setengah menjauhi nol.
/// [b] harus > 0.
int roundDiv(int a, int b) {
  assert(b > 0);
  if (a >= 0) return (2 * a + b) ~/ (2 * b);
  return -((-2 * a + b) ~/ (2 * b));
}

// ─── Nama item & kamus kategori ──────────────────────────────────────────

final _qtyUnit = RegExp(
    r'\d+(?:[.,]\d+)?\s*(?:ml|gr|gram|g|kg|ltr|liter|l|pcs|pc|x)?\b',
    caseSensitive: false);
final _nonLetter = RegExp(r'[^a-z\s]');
final _spaces = RegExp(r'\s+');

/// Kunci memori kategori: huruf kecil, tanpa angka+satuan (ml, gr, g, kg,
/// l, pcs), tanpa tanda baca, spasi tunggal.
/// Contoh: `"SUSU UHT 250ML"` → `"susu uht"`.
String normalizeItemName(String name) => name
    .toLowerCase()
    .replaceAll(_qtyUnit, ' ')
    .replaceAll(_nonLetter, ' ')
    .replaceAll(_spaces, ' ')
    .trim();

/// Kelompok kata kunci → kandidat nama kategori (dicocokkan tanpa beda
/// huruf besar/kecil ke kategori pengeluaran yang ada, urut prioritas).
class _KeywordGroup {
  const _KeywordGroup(this.categoryNames, this.keywords);
  final List<String> categoryNames;
  final List<String> keywords;
}

const _keywordGroups = <_KeywordGroup>[
  _KeywordGroup([
    'Makan',
    'Makanan',
    'Jajan',
    'Belanja'
  ], [
    'susu',
    'roti',
    'mie',
    'mi',
    'indomie',
    'sarimi',
    'supermi',
    'sedaap',
    'teh',
    'kopi',
    'air',
    'aqua',
    'minuman',
    'snack',
    'keripik',
    'kripik',
    'chitato',
    'taro',
    'oreo',
    'biskuit',
    'biscuit',
    'wafer',
    'coklat',
    'cokelat',
    'permen',
    'gula',
    'beras',
    'telur',
    'telor',
    'minyak goreng',
    'tepung',
    'kecap',
    'saos',
    'saus',
    'sambal',
    'garam',
    'bumbu',
    'masako',
    'royco',
    'ayam',
    'daging',
    'ikan',
    'sosis',
    'nugget',
    'bakso',
    'nasi',
    'sayur',
    'buah',
    'apel',
    'jeruk',
    'pisang',
    'mangga',
    'yogurt',
    'yoghurt',
    'keju',
    'mentega',
    'margarin',
    'selai',
    'sereal',
    'oat',
    'jus',
    'juice',
    'soda',
    'cola',
    'sprite',
    'fanta',
    'pocari',
    'mizone',
    'yakult',
    'ultra',
    'ultramilk',
    'frisian',
    'bear brand',
    'milo',
    'dancow',
    'nescafe',
    'kapal api',
    'good day',
    'pucuk',
    'sosro',
    'fruit tea',
    'le minerale',
    'cleo',
    'es krim',
    'ice cream',
    'walls',
    'pop mie',
    'burger',
    'pizza',
    'kentang',
    'tahu',
    'tempe',
    'kue',
    'donat',
    'cake',
    'sandwich',
    'onigiri',
    'makanan',
    'makan',
    'lauk',
    'camilan',
    'cemilan',
    'kacang',
    'jelly',
    'agar',
    'madu',
    'sirup',
    'kental manis',
    'krimer',
    'creamer',
  ]),
  _KeywordGroup([
    'Kebutuhan rumah',
    'Rumah tangga',
    'Rumah',
    'Belanja'
  ], [
    'sabun',
    'tisu',
    'tissue',
    'deterjen',
    'detergen',
    'pasta gigi',
    'odol',
    'sikat gigi',
    'shampo',
    'sampo',
    'shampoo',
    'kondisioner',
    'conditioner',
    'pewangi',
    'pelembut',
    'softener',
    'molto',
    'rinso',
    'so klin',
    'soklin',
    'attack',
    'daia',
    'sunlight',
    'mama lemon',
    'pembersih',
    'pel',
    'wipol',
    'super pell',
    'vixal',
    'bayclin',
    'pemutih',
    'lifebuoy',
    'lux',
    'giv',
    'nuvo',
    'dettol',
    'dove',
    'pepsodent',
    'ciptadent',
    'closeup',
    'close up',
    'sunsilk',
    'pantene',
    'clear',
    'lifebuoy shampoo',
    'emeron',
    'zinc',
    'paseo',
    'nice',
    'see u',
    'baygon',
    'hit',
    'obat nyamuk',
    'kapur barus',
    'kamper',
    'stella',
    'pengharum',
    'kantong plastik',
    'kantong sampah',
    'trash bag',
    'plastik',
    'sedotan',
    'lampu',
    'baterai',
    'batre',
    'korek',
    'spons',
    'sponge',
    'sapu',
    'ember',
    'gas',
    'elpiji',
    'lpg',
    'galon',
    'pembalut',
    'charm',
    'laurier',
    'softex',
    'popok',
    'diapers',
    'pampers',
    'mamypoko',
    'sweety',
    'merries',
    'cotton bud',
    'kapas',
    'deodoran',
    'deodorant',
    'rexona',
    'body lotion',
    'lotion',
    'handbody',
    'citra',
    'vaseline',
    'biore',
    'pond',
    'ponds',
    'garnier',
    'wardah',
    'facial wash',
    'cuci piring',
    'cuci tangan',
    'hand soap',
    'hand sanitizer',
    'sanitizer',
    'alumunium foil',
    'aluminium foil',
    'plastik wrap',
  ]),
  _KeywordGroup([
    'Transport',
    'Transportasi',
    'Bensin'
  ], [
    'bensin',
    'pertalite',
    'pertamax',
    'solar',
    'dexlite',
    'shell',
    'bbm',
    'parkir',
    'tol',
    'e toll',
    'etoll',
    'ojek',
    'ojol',
    'gojek',
    'grab',
    'maxim',
    'taksi',
    'taxi',
    'bus',
    'busway',
    'transjakarta',
    'krl',
    'kereta',
    'mrt',
    'lrt',
    'tiket kereta',
    'oli',
    'tambal ban',
    'servis motor',
  ]),
  _KeywordGroup([
    'Kuota',
    'Pulsa',
    'Internet'
  ], [
    'pulsa',
    'kuota',
    'paket data',
    'voucher data',
    'telkomsel',
    'simpati',
    'indosat',
    'im3',
    'xl',
    'axis',
    'smartfren',
    'tri',
    'by u',
    'byu',
    'indihome',
    'wifi',
  ]),
  _KeywordGroup([
    'Kesehatan',
    'Obat'
  ], [
    'obat',
    'vitamin',
    'paracetamol',
    'parasetamol',
    'panadol',
    'bodrex',
    'promag',
    'antangin',
    'tolak angin',
    'betadine',
    'plester',
    'hansaplast',
    'masker',
    'minyak kayu putih',
    'kayu putih',
    'balsem',
    'salep',
    'suplemen',
    'sakit kepala',
    'oralit',
    'enervon',
    'redoxon',
    'imboost',
  ]),
  _KeywordGroup([
    'Nongkrong',
    'Hiburan'
  ], [
    'boba',
    'latte',
    'cappuccino',
    'americano',
    'espresso',
    'frappe',
    'matcha',
    'kopi susu',
  ]),
  _KeywordGroup([
    'Listrik',
    'Tagihan',
    'Kos'
  ], [
    'token listrik',
    'listrik',
    'pln',
    'pdam',
  ]),
  _KeywordGroup([
    'Pakaian',
    'Fashion',
    'Belanja'
  ], [
    'baju',
    'kaos',
    'kemeja',
    'celana',
    'rok',
    'jaket',
    'sepatu',
    'sandal',
    'sendal',
    'kaus kaki',
    'topi',
    'jilbab',
    'hijab',
    'kerudung',
    'pakaian',
  ]),
  _KeywordGroup([
    'Pendidikan',
    'Alat tulis',
    'Belanja'
  ], [
    'pulpen',
    'pena',
    'pensil',
    'penghapus',
    'buku tulis',
    'buku',
    'kertas',
    'spidol',
    'stabilo',
    'map',
    'lem',
    'gunting',
    'penggaris',
    'fotokopi',
    'fotocopy',
    'print',
  ]),
  _KeywordGroup([
    'Hewan peliharaan',
    'Peliharaan',
    'Belanja'
  ], [
    'whiskas',
    'me o',
    'meo',
    'pakan kucing',
    'makanan kucing',
    'pasir kucing',
    'pakan',
    'royal canin',
    'pedigree',
  ]),
];

/// Kandidat nama kategori untuk [itemName] dari kamus kata kunci (urut
/// prioritas), kosong jika tidak ada kata kunci yang cocok. Kata kunci
/// dicocokkan per kata utuh; bila beberapa cocok, kata kunci terpanjang
/// menang (mis. "kopi susu" → Nongkrong, bukan "susu" → Makan).
List<String> keywordCategoryNames(String itemName) {
  final words = normalizeItemName(itemName).split(' ');
  if (words.length == 1 && words.first.isEmpty) return const [];
  final padded = ' ${words.join(' ')} ';
  _KeywordGroup? best;
  var bestLen = 0;
  for (final group in _keywordGroups) {
    for (final k in group.keywords) {
      if (k.length > bestLen && padded.contains(' $k ')) {
        best = group;
        bestLen = k.length;
      }
    }
  }
  return best?.categoryNames ?? const [];
}

/// Id kategori pengeluaran dari kamus kata kunci; null jika tidak ada
/// kata kunci/kategori yang cocok. [expenseCategories] = kategori
/// pengeluaran yang ada.
int? matchCategoryByKeyword(String itemName, List<Category> expenseCategories) {
  for (final name in keywordCategoryNames(itemName)) {
    final lower = name.toLowerCase();
    for (final c in expenseCategories) {
      if (c.name.trim().toLowerCase() == lower) return c.id;
    }
  }
  return null;
}

// ─── Dompet dari metode bayar ────────────────────────────────────────────

const _cashMethods = {'TUNAI', 'CASH', 'KONTAN'};

/// Kata umum metode bayar yang tidak menunjuk dompet tertentu.
const _genericMethodWords = {
  'DEBIT',
  'DEBET',
  'KREDIT',
  'CREDIT',
  'KARTU',
  'CARD',
  'QRIS',
  'QR',
  'EDC',
  'TRANSFER',
  'NON',
  'NONTUNAI',
  'BAYAR',
  'PEMBAYARAN',
  'VIA',
  'BANK',
  'EMONEY',
  'MONEY',
  'WALLET',
  'EWALLET',
};

/// Terlalu mirip nama lain bila dicocokkan "mengandung" (DANA ⊂ Danamon).
const _noLooseMatch = {'dana'};

String _compact(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

List<String> _words(String s) => s
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9]+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// Tebak dompet dari [paymentMethod] (kontrak T-45 poin 9):
/// TUNAI/CASH → dompet cash aktif pertama; nama bank/e-wallet (BCA,
/// MANDIRI, GOPAY, SHOPEEPAY, …, juga "DEBIT BCA") → dompet aktif yang
/// namanya mengandung nama itu; DEBIT/QRIS/tak cocok → [defaultWalletId]
/// bila aktif, selain itu dompet aktif pertama (urut id) yang bukan
/// paylater (paylater hanya dipilih bila cuma itu dompet aktifnya). Null
/// hanya jika tidak ada dompet aktif sama sekali.
int? matchWalletForPayment(
  String? paymentMethod,
  List<Wallet> wallets, {
  int? defaultWalletId,
}) {
  final active = wallets.where((w) => !w.archived).toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  if (active.isEmpty) return null;

  final method = (paymentMethod ?? '').trim().toUpperCase();
  if (method.isNotEmpty) {
    final tokens =
        method.split(RegExp(r'[^A-Z0-9]+')).where((t) => t.isNotEmpty).toList();
    if (tokens.any(_cashMethods.contains)) {
      for (final w in active) {
        if (w.kind == WalletKind.cash) return w.id;
      }
    } else {
      // Token spesifik + gabungan seluruh metode (mis. "SHOPEE PAY").
      final candidates = <String>{
        for (final t in tokens)
          if (!_genericMethodWords.contains(t) && t.length >= 2)
            t.toLowerCase(),
        if (tokens.length > 1)
          _compact(
              tokens.where((t) => !_genericMethodWords.contains(t)).join()),
      }..remove('');
      // Lintasan ketat dulu (nama/kata sama persis), baru longgar
      // (mengandung, mis. BRI → "BRImo").
      for (final c in candidates) {
        for (final w in active) {
          if (_compact(w.name) == c || _words(w.name).contains(c)) return w.id;
        }
      }
      for (final c in candidates) {
        if (c.length < 3 || _noLooseMatch.contains(c)) continue;
        for (final w in active) {
          if (_compact(w.name).contains(c)) return w.id;
        }
      }
    }
  }

  if (defaultWalletId != null && active.any((w) => w.id == defaultWalletId)) {
    return defaultWalletId;
  }
  return (active.where((w) => w.kind != WalletKind.paylater).firstOrNull ??
          active.first)
      .id;
}
