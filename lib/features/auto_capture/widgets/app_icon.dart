import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../auto_capture_controller.dart';

/// Ikon aplikasi 38 px di kotak bergaris (isi di-clip di dalam garis).
/// Ikon dimuat saat widget ini dibangun (baris tampil); cadangan = huruf awal.
class AppIcon extends ConsumerWidget {
  const AppIcon({super.key, required this.packageName, required this.label});

  final String packageName;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(appIconProvider(packageName)).valueOrNull;
    return BrutalBox(
      width: AppSize.menuIcon,
      height: AppSize.menuIcon,
      color: AppColors.sky,
      radius: AppRadius.txIcon,
      border: AppStroke.thin,
      shadow: AppShadow.none,
      padding: EdgeInsets.zero,
      alignment: Alignment.center,
      clip: true,
      child: bytes == null
          ? Text(appInitial(label), style: AppText.labelHeavy)
          : SizedBox.expand(
              child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true),
            ),
    );
  }
}
