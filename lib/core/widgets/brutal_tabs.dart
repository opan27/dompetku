import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_box.dart' show innerRadius;

/// Satu opsi di [BrutalTabs].
class BrutalTabItem<T> {
  const BrutalTabItem({required this.value, required this.label, this.activeColor = AppColors.yellow});

  final T value;
  final String label;

  /// Warna sel saat aktif (Keluar peach, Masuk mint, Transfer sky; default yellow).
  final Color activeColor;
}

/// Segmented control 2–3 opsi: kontainer putih bergaris 2.5, radius 16, tinggi 44,
/// sel dipisah garis 2.5, sel aktif diwarnai.
class BrutalTabs<T> extends StatelessWidget {
  const BrutalTabs({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  }) : assert(items.length >= 2);

  final List<BrutalTabItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.button);
    return Container(
      // Tinggi sel 44 (area sentuh) + garis atas-bawah, sesuai desain.
      height: AppSize.tabs + 2 * AppStroke.medium,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.ink, width: AppStroke.medium),
      ),
      // Sel di-clip di dalam garis (bukan di tepi luar): sel aktif tidak keluar
      // sudut dan garis tepi tetap utuh.
      child: ClipRRect(
        borderRadius: innerRadius(radius, AppStroke.medium),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) Expanded(child: _cell(items[i], last: i == items.length - 1)),
          ],
        ),
      ),
    );
  }

  Widget _cell(BrutalTabItem<T> item, {required bool last}) {
    final active = item.value == value;
    void onTap() => onChanged(item.value);
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppDuration.select,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? item.activeColor : AppColors.surface,
            border: last ? null : const Border(right: BorderSide(color: AppColors.ink, width: AppStroke.medium)),
          ),
          child: Text(item.label, style: AppText.tab, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}
