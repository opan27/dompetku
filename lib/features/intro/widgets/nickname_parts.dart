import 'package:flutter/widgets.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Baris atas langkah nama panggilan: tombol kembali 44 (ke Intro), logo,
/// badge "LANGKAH 1/3" (2/3 & 3/3 = Buat PIN & konfirmasi).
class NicknameHeader extends StatelessWidget {
  const NicknameHeader({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSize.iconButton,
      child: Row(
        children: [
          BrutalIconButton(
            icon: const BrutalIcon(BrutalIcons.back),
            label: 'Kembali ke intro',
            onPressed: onBack,
          ),
          const SizedBox(width: AppSpace.lg),
          const Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('dompetku', style: AppText.introLogoSmall, maxLines: 1),
            ),
          ),
          const SizedBox(width: AppSpace.lg),
          const BrutalChip(label: 'LANGKAH 1/3', size: BrutalChipSize.large),
        ],
      ),
    );
  }
}

/// Dompi 104 + balon "Yuk kenalan!" (docs/design/05-masuk.html, tab Daftar).
class NicknameGreeting extends StatelessWidget {
  const NicknameGreeting({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const DompiMascot(mood: DompiMood.happy, size: AppSize.dompiCard, excludeFromSemantics: true),
        const SizedBox(width: AppSpace.xs),
        Flexible(
          child: Padding(
            // Balon naik sejajar wajah Dompi; sisa kanan untuk bayangan balon.
            padding: const EdgeInsets.only(bottom: AppSpace.nicknameBubbleLift, right: AppShadow.m),
            child: SpeechBubble(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(header: true, child: const Text('Yuk kenalan!', style: AppText.introBubbleTitle)),
                  const SizedBox(height: AppSpace.xxs),
                  const Text('Dompi enaknya manggil kamu apa?', style: AppText.hint),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
