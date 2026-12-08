import 'package:flutter/material.dart';

import 'tokens.dart';

// Pintu masuk tunggal: cukup `import 'core/theme.dart'` untuk token + helper.
export 'tokens.dart';
export 'utils/color.dart';
export 'utils/format.dart';

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: AppText.family,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.green, surface: AppColors.bg),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: AppText.title,
    ),
    tooltipTheme: const TooltipThemeData(
      textStyle: TextStyle(fontFamily: AppText.family, color: AppColors.surface, fontWeight: FontWeight.w700),
      decoration: BoxDecoration(color: AppColors.ink),
    ),
  );
}
