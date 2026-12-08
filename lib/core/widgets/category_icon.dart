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
      _ => BrutalIcons.grid,
    };
