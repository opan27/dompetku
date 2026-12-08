import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'gallery_section.dart';

/// Demo CategoryTile, TxRow, WalletCard dengan data contoh dari desain.
class FinanceDemos extends StatefulWidget {
  const FinanceDemos({super.key});

  @override
  State<FinanceDemos> createState() => _FinanceDemosState();
}

class _FinanceDemosState extends State<FinanceDemos> {
  static const _cats = [
    ('Makan', BrutalIcons.food, AppColors.peach),
    ('Transport', BrutalIcons.transport, AppColors.sky),
    ('Kos', BrutalIcons.rent, AppColors.lilac),
    ('Kuota', BrutalIcons.wifi, AppColors.mint),
    ('Nongkrong', BrutalIcons.coffee, AppColors.pink),
    ('Belanja', BrutalIcons.bag, AppColors.butter),
  ];

  static const _wallets = [
    ('BCA', 'Bank', 2800000, AppColors.sky),
    ('GoPay', 'E-wallet', 650000, AppColors.mint),
    ('Dana', 'E-wallet', 450000, AppColors.lilac),
    ('Cash', 'Tunai', -35000, AppColors.peach),
  ];

  int _cat = 0;
  int _wallet = 0;

  @override
  Widget build(BuildContext context) {
    void tap(String what) => galleryToast(context, what);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'CategoryTile',
          note: 'Terpilih: kuning, bayangan 5, naik −2. Geser ke samping.',
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(children: [
                for (var i = 0; i < _cats.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.lg),
                  CategoryTile(
                    label: _cats[i].$1,
                    icon: BrutalIcon(_cats[i].$2, size: AppSize.categoryIcon),
                    color: _cats[i].$3,
                    selected: i == _cat,
                    onTap: () => setState(() => _cat = i),
                  ),
                ],
                const SizedBox(width: AppSpace.lg),
                const CategoryTile(
                  label: 'Nonaktif',
                  icon: BrutalIcon(BrutalIcons.bag, size: AppSize.categoryIcon),
                  color: AppColors.butter,
                  onTap: null,
                ),
              ]),
            ),
          ],
        ),
        GallerySection(
          title: 'TxRow',
          note: 'Masuk hijau +, keluar −, badge AUTO, garis putus-putus.',
          children: [
            BrutalBox(
              shadow: AppShadow.l,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.xxs),
              child: Column(children: [
                TxRow(
                  title: 'Makan siang',
                  initials: 'MK',
                  meta: 'GoPay · 12.10',
                  amount: 25000,
                  kind: TxRowKind.expense,
                  color: AppColors.peach,
                  auto: true,
                  divider: true,
                  onTap: () => tap('Makan siang'),
                ),
                TxRow(
                  title: 'Gaji Desember',
                  initials: '+',
                  meta: 'BCA · 09.00',
                  amount: 5500000,
                  kind: TxRowKind.income,
                  color: AppColors.mint,
                  divider: true,
                  onTap: () => tap('Gaji Desember'),
                ),
                const TxRow(
                  title: 'Pindah ke Dana',
                  meta: 'BCA → Dana · kemarin',
                  amount: 100000,
                  kind: TxRowKind.transfer,
                  color: AppColors.sky,
                ),
              ]),
            ),
          ],
        ),
        GallerySection(
          title: 'WalletCard',
          note: 'Tap kartu buat pilih; yang terpilih punya 3 tombol aksi.',
          children: [
            for (var i = 0; i < _wallets.length; i++)
              WalletCard(
                name: _wallets[i].$1,
                kindLabel: _wallets[i].$2,
                balance: _wallets[i].$3,
                color: _wallets[i].$4,
                selected: i == _wallet,
                onTap: () => setState(() => _wallet = i),
                onTopUp: () => tap('Top up ${_wallets[i].$1}'),
                onTransfer: () => tap('Transfer ${_wallets[i].$1}'),
                onHistory: () => tap('Riwayat ${_wallets[i].$1}'),
              ),
          ],
        ),
      ],
    );
  }
}
