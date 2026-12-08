import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'gallery_section.dart';

/// Demo BrutalBox, SpeechBubble, BrutalBottomNav.
class SurfaceDemos extends StatefulWidget {
  const SurfaceDemos({super.key});

  @override
  State<SurfaceDemos> createState() => _SurfaceDemosState();
}

class _SurfaceDemosState extends State<SurfaceDemos> {
  int _nav = 0;

  // Lebar minimum nav: 5 slot + padding kiri-kanan.
  static const _navMinWidth = AppSize.navSlot * 5 + AppSpace.md * 2;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'BrutalBox',
          note: 'Bayangan: none · S · M · L · L+ · XL',
          children: [
            GalleryWrap(children: [
              for (final (name, s) in const [
                ('0', AppShadow.none),
                ('S', AppShadow.s),
                ('M', AppShadow.m),
                ('L', AppShadow.l),
                ('L+', AppShadow.lPlus),
                ('XL', AppShadow.xl),
              ])
                BrutalBox(
                  shadow: s,
                  radius: AppRadius.tile,
                  padding: AppSpace.chipLarge,
                  child: Text(name, style: AppText.label),
                ),
            ]),
            const BrutalBox(
              color: AppColors.yellow,
              radius: AppRadius.hero,
              shadow: AppShadow.xl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kartu hero kuning', style: AppText.body),
                  SizedBox(height: AppSpace.xs),
                  Text('Radius 24, bayangan XL', style: AppText.caption),
                ],
              ),
            ),
            GalleryWrap(children: [
              for (final c in const [AppColors.mint, AppColors.peach, AppColors.sky, AppColors.lilac, AppColors.pink])
                BrutalBox(
                  color: c,
                  width: AppSize.minTouch,
                  height: AppSize.minTouch,
                  radius: AppRadius.tile,
                  border: AppStroke.medium,
                  shadow: AppShadow.s,
                  padding: EdgeInsets.zero,
                  child: const SizedBox.shrink(),
                ),
            ]),
          ],
        ),
        const GallerySection(
          title: 'SpeechBubble',
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SpeechBubble(text: 'Halo! Aku Dompi, penjaga duitmu.'),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: SpeechBubble(
                text: 'Waduh! Budget nongkrong udah jebol Rp 50rb.',
                color: AppColors.peach,
                tailRight: true,
              ),
            ),
          ],
        ),
        GallerySection(
          title: 'BrutalBottomNav',
          note: 'Tap slot buat ganti yang aktif; tombol + di tengah.',
          children: [
            LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: SizedBox(
                  width: math.max(c.maxWidth, _navMinWidth),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: BrutalBottomNav(
                      currentIndex: _nav,
                      onTap: (i) => setState(() => _nav = i),
                      onAdd: () => galleryToast(context, 'Catat transaksi'),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
