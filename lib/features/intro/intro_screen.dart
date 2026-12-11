import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../core/app_flavor.dart';
import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'widgets/intro_hero.dart';

/// Intro (PRD §6.1, docs/design/01-intro.html): hanya saat pertama kali
/// (belum ada PIN). "Mulai" → langkah nama panggilan → Buat PIN.
///
/// Intro jadi satu-satunya route di tumpukan (dialihkan router), jadi back
/// sistem di sini keluar aplikasi, tidak kembali ke layar kunci.
class IntroScreen extends ConsumerWidget {
  const IntroScreen({super.key});

  /// Kalimat pembuka; flavor lite tidak membaca notifikasi, jadi tidak
  /// menjanjikan "catat otomatis".
  static String leadFor(AppFlavor flavor) => flavor.hasNotificationListener
      ? 'Catat otomatis, budget jelas, nabung jadi seru bareng Dompi.'
      : 'Catat cepat, budget jelas, nabung jadi seru bareng Dompi.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const gap = SizedBox(height: AppSpace.section);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned(top: AppSize.introDecoTop, right: AppSize.introDecoRight, child: IntroDeco()),
          SafeArea(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: AppSize.introTextScaleMax,
              child: Padding(
                padding: AppSpace.introScreen,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(
                      height: AppSize.iconButton,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('dompetku', style: AppText.introLogo, maxLines: 1),
                      ),
                    ),
                    gap,
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: BrutalChip(label: 'ATUR DUIT TANPA PUSING', size: BrutalChipSize.large),
                    ),
                    gap,
                    const IntroTitle(),
                    gap,
                    Text(leadFor(ref.watch(appFlavorProvider)), style: AppText.introLead),
                    gap,
                    const Expanded(child: IntroHero()),
                    gap,
                    BrutalButton(label: 'Mulai', onPressed: () => context.go(AppRoutes.introName)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
