import 'package:flutter/material.dart';

import '../tokens.dart';

/// Sakelar bergaris 56×32: track greenLight (nyala) / track (mati), knob putih 23 px.
/// Area sentuh minimal 44 px.
class BrutalToggle extends StatelessWidget {
  const BrutalToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
  });

  final bool value;

  /// `null` = nonaktif.
  final ValueChanged<bool>? onChanged;

  /// Label aksesibilitas, mis. "Buka pakai sidik jari".
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final onTap = enabled ? () => onChanged!(!value) : null;
    return Semantics(
      container: true,
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: AppSize.minTouch, minHeight: AppSize.minTouch),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Opacity(
              opacity: enabled ? 1 : AppMotion.disabledOpacity,
              child: AnimatedContainer(
                duration: AppDuration.select,
                width: AppSize.toggleWidth,
                height: AppSize.toggleHeight,
                padding: const EdgeInsets.all(AppSize.toggleInset),
                decoration: BoxDecoration(
                  color: value ? AppColors.greenLight : AppColors.track,
                  borderRadius: BorderRadius.circular(AppSize.toggleHeight / 2),
                  border: Border.all(color: AppColors.ink, width: AppStroke.medium),
                ),
                child: AnimatedAlign(
                  duration: AppDuration.select,
                  curve: Curves.easeOut,
                  alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: AppSize.toggleKnob,
                    height: AppSize.toggleKnob,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ink, width: AppStroke.medium),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
