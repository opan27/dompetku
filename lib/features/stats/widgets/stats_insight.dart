import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_router.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Dompi + balon chat berisi [text] (insight / sapaan keadaan kosong).
class StatsDompiBubble extends StatelessWidget {
  const StatsDompiBubble({super.key, required this.text, this.mood = DompiMood.happy});

  final String text;
  final DompiMood mood;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        DompiMascot(mood: mood, size: AppSize.dompiSmall, excludeFromSemantics: true),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.statsBubbleLift),
            child: SpeechBubble(key: const Key('stats-insight'), text: text, color: AppColors.peach),
          ),
        ),
      ],
    );
  }
}

/// Keadaan kosong: belum ada pengeluaran di 6 bulan ini.
class StatsEmpty extends StatelessWidget {
  const StatsEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('stats-empty'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StatsDompiBubble(
          mood: DompiMood.wave,
          text: 'Belum ada pengeluaran yang bisa dihitung. Yuk catat jajan pertamamu, nanti grafiknya muncul di sini!',
        ),
        const SizedBox(height: AppSpace.section),
        BrutalButton(
          label: 'Catat pengeluaran',
          icon: const BrutalIcon(BrutalIcons.plus, color: AppColors.onGreen, strokeWidth: AppStroke.iconBold),
          onPressed: () => context.push(AppRoutes.add),
        ),
      ],
    );
  }
}
