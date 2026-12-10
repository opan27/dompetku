import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// Badge angka merah bulat (tinggi 20, garis 2, teks 11/900 putih) untuk
/// pojok tombol ikon, mis. jumlah notifikasi. Lebih dari
/// [AppSize.countBadgeMax] tampil "9+". Dekoratif: jumlahnya dibacakan lewat
/// label tombol, jadi badge sendiri tidak masuk pohon semantik.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});

  final int count;

  /// Teks badge: "3", "9+".
  static String textOf(int count) => count > AppSize.countBadgeMax ? '${AppSize.countBadgeMax}+' : '$count';

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.red,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.ink, width: AppStroke.thin),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: AppSize.countBadge, minHeight: AppSize.countBadge),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
            // Badge berukuran tetap: tidak ikut skala teks sistem supaya
            // tidak menutupi ikon lonceng.
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: MediaQuery.withNoTextScaling(
                child: Text(textOf(count), style: AppText.badge.copyWith(color: AppColors.surface, height: 1)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
