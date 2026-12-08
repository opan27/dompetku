import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import 'widgets/button_demos.dart';
import 'widgets/finance_demos.dart';
import 'widgets/keypad_demo.dart';
import 'widgets/mascot_demos.dart';
import 'widgets/progress_input_demos.dart';
import 'widgets/selection_demos.dart';
import 'widgets/surface_demos.dart';

/// Galeri semua komponen inti beserta varian & state-nya.
/// Hanya didaftarkan di router saat `kDebugMode` (lihat lib/app_router.dart).
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({super.key});

  static const routePath = '/dev/gallery';

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            Row(
              children: [
                if (canPop) ...[
                  BrutalIconButton(
                    icon: const BrutalIcon(BrutalIcons.back),
                    label: 'Kembali',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: AppSpace.xl),
                ],
                const Expanded(child: Text('Galeri komponen', style: AppText.title)),
                const BrutalChip(label: 'DEBUG', color: AppColors.yellow),
              ],
            ),
            const SizedBox(height: AppSpace.section),
            const SpeechBubble(text: 'Ini etalase komponenku. Pencet-pencet aja, aman kok!'),
            const ButtonDemos(),
            const SelectionDemos(),
            const FinanceDemos(),
            const ProgressInputDemos(),
            const KeypadDemo(),
            const MascotDemos(),
            const SurfaceDemos(),
            const SizedBox(height: AppSpace.huge),
          ],
        ),
      ),
    );
  }
}
