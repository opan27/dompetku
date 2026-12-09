import 'brutal_icon.dart';

/// Peta nama ikon kategori di DB (kolom `categories.icon`, mis. 'food',
/// 'bike') ke ikon garis [BrutalIcons]. Nama yang tidak dikenal → [BrutalIcons.grid].
BrutalIcons categoryIconOf(String name) => switch (name) {
      'food' => BrutalIcons.food,
      'bike' || 'transport' => BrutalIcons.transport,
      'home' || 'rent' => BrutalIcons.rent,
      'wifi' => BrutalIcons.wifi,
      'coffee' => BrutalIcons.coffee,
      'bag' => BrutalIcons.bag,
      // Belum ada ikon koper; dompet cukup mewakili gaji/pemasukan kerja.
      'work' || 'wallet' => BrutalIcons.wallet,
      'plus' => BrutalIcons.plus,
      'target' => BrutalIcons.target,
      'gift' => BrutalIcons.gift,
      'health' => BrutalIcons.health,
      'book' => BrutalIcons.book,
      'bill' => BrutalIcons.bill,
      _ => BrutalIcons.grid,
    };

/// Pilihan ikon di form kategori: (nama di DB, label pembaca layar).
const categoryIconChoices = <(String, String)>[
  ('food', 'Makan'),
  ('bike', 'Transport'),
  ('home', 'Rumah'),
  ('wifi', 'Internet'),
  ('coffee', 'Nongkrong'),
  ('bag', 'Belanja'),
  ('bill', 'Tagihan'),
  ('health', 'Kesehatan'),
  ('book', 'Pendidikan'),
  ('gift', 'Hadiah'),
  ('work', 'Kerja'),
  ('target', 'Tabungan'),
  ('plus', 'Lainnya'),
  ('grid', 'Umum'),
];
