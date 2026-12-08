import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'gallery_section.dart';

/// Demo BrutalPressable, BrutalButton, BrutalIconButton, BrutalIcon.
class ButtonDemos extends StatelessWidget {
  const ButtonDemos({super.key});

  @override
  Widget build(BuildContext context) {
    void tap(String what) => galleryToast(context, 'Kepencet: $what');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'BrutalButton',
          note: 'Tekan & tahan buat lihat efek kepencet.',
          children: [
            for (final v in BrutalButtonVariant.values)
              BrutalButton(label: 'Varian ${v.name}', variant: v, onPressed: () => tap(v.name)),
            const GalleryLabel('Ukuran: large · medium · small'),
            for (final s in BrutalButtonSize.values)
              BrutalButton(label: 'Ukuran ${s.name}', size: s, onPressed: () => tap(s.name)),
            BrutalButton(
              label: 'Pakai ikon',
              variant: BrutalButtonVariant.yellow,
              icon: const BrutalIcon(BrutalIcons.scan, size: AppSize.iconLarge),
              onPressed: () => tap('ikon'),
            ),
            const BrutalButton(label: 'Nonaktif', onPressed: null),
            GalleryWrap(children: [
              BrutalButton(
                label: '+ Tabung',
                variant: BrutalButtonVariant.yellow,
                size: BrutalButtonSize.small,
                expand: false,
                onPressed: () => tap('+ Tabung'),
              ),
              BrutalButton(
                label: 'Warna kustom',
                size: BrutalButtonSize.small,
                variant: BrutalButtonVariant.white,
                color: AppColors.lilac,
                expand: false,
                onPressed: () => tap('warna kustom'),
              ),
            ]),
          ],
        ),
        GallerySection(
          title: 'BrutalIconButton',
          note: 'Kotak 44×44, label jadi tooltip & Semantics.',
          children: [
            GalleryWrap(children: [
              BrutalIconButton(
                icon: const BrutalIcon(BrutalIcons.back),
                label: 'Kembali',
                onPressed: () => tap('Kembali'),
              ),
              BrutalIconButton(
                icon: const BrutalIcon(BrutalIcons.bell),
                label: 'Notifikasi',
                onPressed: () => tap('Notifikasi'),
                badge: const BrutalChip(label: '3', color: AppColors.red),
              ),
              BrutalIconButton(
                icon: const BrutalIcon(BrutalIcons.plus),
                label: 'Tambah',
                color: AppColors.yellow,
                onPressed: () => tap('Tambah'),
              ),
              const BrutalIconButton(
                icon: BrutalIcon(BrutalIcons.eye),
                label: 'Nonaktif',
                onPressed: null,
              ),
            ]),
          ],
        ),
        GallerySection(
          title: 'BrutalPressable',
          note: 'Dasar semua elemen yang bisa ditekan.',
          children: [
            GalleryWrap(children: [
              BrutalPressable(
                onPressed: () => tap('ubin'),
                color: AppColors.mint,
                width: AppSize.quickAction,
                height: AppSize.quickAction,
                radius: AppRadius.categoryTile,
                semanticLabel: 'Ubin contoh',
                child: const BrutalIcon(BrutalIcons.transfer, size: AppSize.iconLarge),
              ),
              BrutalPressable(
                onPressed: () => tap('terpilih'),
                selected: true,
                color: AppColors.yellow,
                shadow: AppShadow.lPlus,
                width: AppSize.quickAction,
                height: AppSize.quickAction,
                radius: AppRadius.categoryTile,
                semanticLabel: 'Ubin terpilih',
                child: const BrutalIcon(BrutalIcons.target, size: AppSize.iconLarge),
              ),
            ]),
          ],
        ),
        GallerySection(
          title: 'BrutalIcon',
          children: [
            GalleryWrap(children: [
              for (final i in BrutalIcons.values)
                Tooltip(message: i.name, child: BrutalIcon(i, size: AppSize.iconLarge)),
              const BrutalIcon(BrutalIcons.home, size: AppSize.iconLarge, fill: AppColors.mint),
              const BrutalIcon(BrutalIcons.plus, size: AppSize.iconLarge, color: AppColors.green),
            ]),
          ],
        ),
      ],
    );
  }
}
