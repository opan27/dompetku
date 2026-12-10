import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Area Dompi di Intro: balon "Halo! Aku Dompi" di kiri atas, Dompi melambai
/// di tengah (sedikit turun). Dompi mengecil mengikuti sisa tinggi layar dan
/// disembunyikan kalau terlalu sempit, supaya tombol "Mulai" tetap terlihat.
class IntroHero extends StatelessWidget {
  const IntroHero({super.key});

  static const greeting = 'Halo! Aku Dompi,\npenjaga duitmu.';

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = math.min(AppSize.dompiHero, box.maxHeight - AppSpace.introDompiTop);
      return Stack(
        // Bayangan balon tidak terpotong.
        clipBehavior: Clip.none,
        children: [
          if (size >= AppSize.introDompiMin)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.introDompiTop),
              child: Center(
                // Balon sudah membacakan sapaan; Dompi cuma hiasan.
                child: DompiMascot(mood: DompiMood.wave, size: size, excludeFromSemantics: true),
              ),
            ),
          const Positioned(
            left: 0,
            top: AppSpace.introBubbleTop,
            child: SpeechBubble(text: greeting, style: AppText.introBubble),
          ),
        ],
      );
    });
  }
}

/// Lingkaran dekor mint yang menjorok keluar kanan layar (hiasan).
class IntroDeco extends StatelessWidget {
  const IntroDeco({super.key});

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: SizedBox.square(
        dimension: AppSize.introDeco,
        child: DecoratedBox(decoration: BoxDecoration(color: AppColors.decoMint, shape: BoxShape.circle)),
      ),
    );
  }
}

/// Judul besar dua warna "Duit aman, / hidup tenang." — mengecil kalau
/// layar sempit / teks sistem besar, tidak turun baris.
class IntroTitle extends StatelessWidget {
  const IntroTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: 'Duit aman, hidup tenang.',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Duit aman,\n'),
            TextSpan(text: 'hidup tenang.', style: AppText.introTitle.copyWith(color: AppColors.green)),
          ]),
          style: AppText.introTitle,
        ),
      ),
    );
  }
}
