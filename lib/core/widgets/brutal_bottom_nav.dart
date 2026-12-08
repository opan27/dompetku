import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_icon.dart';
import 'brutal_pressable.dart';

/// Satu slot tujuan di [BrutalBottomNav].
class BrutalNavItem {
  const BrutalNavItem({required this.icon, required this.label});
  final BrutalIcons icon;
  final String label;
}

/// Bottom nav 5 slot: 4 tujuan + tombol tengah "+" hijau yang menonjol.
///
/// Tinggi bar 84, putih, garis atas 3. Slot aktif: label hijau 900, ikon diisi mint.
/// Tombol tengah 60×60 sedikit menonjol di atas bar — pakai
/// `Scaffold(extendBody: true)` agar bagian yang menonjol tidak menutupi latar.
class BrutalBottomNav extends StatelessWidget {
  const BrutalBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.onAdd,
    this.items = defaultItems,
    this.addLabel = 'Catat transaksi',
  }) : assert(items.length == 4);

  /// Indeks 0..3 di [items]; -1 = tidak ada yang aktif.
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onAdd;
  final List<BrutalNavItem> items;
  final String addLabel;

  static const defaultItems = [
    BrutalNavItem(icon: BrutalIcons.home, label: 'Beranda'),
    BrutalNavItem(icon: BrutalIcons.stats, label: 'Statistik'),
    BrutalNavItem(icon: BrutalIcons.target, label: 'Target'),
    BrutalNavItem(icon: BrutalIcons.user, label: 'Akun'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // Tombol tengah: tengahnya 8 px di atas tengah bar → menonjol ±6 px (sesuai desain).
    const overhang = AppSize.navCenterOverhang;
    return SizedBox(
      height: AppSize.navHeight + overhang + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: overhang,
            child: Container(
              padding: EdgeInsets.only(bottom: bottomInset, left: AppSpace.md, right: AppSpace.md),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.ink, width: AppStroke.thick)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _slot(0),
                  _slot(1),
                  const SizedBox(width: AppSize.navSlot),
                  _slot(2),
                  _slot(3),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: BrutalPressable(
                onPressed: onAdd,
                color: AppColors.green,
                width: AppSize.navCenter,
                height: AppSize.navCenter,
                radius: AppRadius.navCenter,
                border: AppStroke.thick,
                shadow: AppShadow.l,
                semanticLabel: addLabel,
                tooltip: addLabel,
                child: const BrutalIcon(
                  BrutalIcons.plus,
                  size: AppSize.navCenterIcon,
                  color: AppColors.onGreen,
                  strokeWidth: AppStroke.iconBold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(int i) {
    final item = items[i];
    final active = i == currentIndex;
    void tap() => onTap(i);
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      onTap: tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: tap,
        child: SizedBox(
          width: AppSize.navSlot,
          height: AppSize.navSlot,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BrutalIcon(item.icon, size: AppSize.navIcon, fill: active ? AppColors.mint : null),
              const SizedBox(height: AppSpace.xs),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: active ? AppText.navActive : AppText.nav,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
