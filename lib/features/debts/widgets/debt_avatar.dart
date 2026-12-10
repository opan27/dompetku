import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../debts_controller.dart';

/// Avatar bulat 48 warna pastel berisi inisial nama (hiasan, tanpa semantik).
class DebtAvatar extends StatelessWidget {
  const DebtAvatar({super.key, required this.name, this.size = AppSize.debtAvatar});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: debtAvatarColor(name),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.ink, width: AppStroke.medium),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xs),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(debtInitials(name), style: AppText.titleSmall, maxLines: 1),
          ),
        ),
      ),
    );
  }
}
