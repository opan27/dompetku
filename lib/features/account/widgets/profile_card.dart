import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../account_controller.dart';

/// Kartu profil kuning: avatar inisial peach, nama panggilan, streak &
/// jumlah dompet, Dompi mengintip di pojok kanan atas.
class ProfileCard extends ConsumerWidget {
  const ProfileCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(accountProfileProvider);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          container: true,
          label: '${p.name}, ${p.line}',
          excludeSemantics: true,
          child: BrutalBox(
            key: const Key('account-profile'),
            color: AppColors.yellow,
            radius: AppRadius.hero,
            shadow: AppShadow.xl,
            padding: AppSpace.profileCard,
            width: double.infinity,
            child: Row(children: [
              BrutalBox(
                width: AppSize.profileAvatar,
                height: AppSize.profileAvatar,
                color: AppColors.peach,
                radius: AppRadius.profileAvatar,
                shadow: AppShadow.none,
                padding: EdgeInsets.zero,
                alignment: Alignment.center,
                child: p.initials == null
                    ? const BrutalIcon(BrutalIcons.user)
                    : Text(p.initials!, style: AppText.title),
              ),
              const SizedBox(width: AppSpace.xxl),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpace.profileDompiInset),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: AppSpace.xxs),
                    Text(p.line, style: AppText.labelHeavy),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        const Positioned(
          right: AppSize.profilePeekRight,
          top: AppSize.profilePeekTop,
          child: DompiMascot(mood: DompiMood.happy, size: AppSize.dompiSmall),
        ),
      ],
    );
  }
}
