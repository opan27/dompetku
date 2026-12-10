import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../home_controller.dart';
import '../home_drafts_controller.dart';
import 'notif_sheet.dart';

/// Header Beranda: logo "dompetku" + sapaan nama panggilan, tombol lonceng 44,
/// avatar inisial 44 peach.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nickname = ref.watch(nicknameProvider).valueOrNull;
    final initials = avatarInitialsOf(nickname);
    final count = ref.watch(homeNotifCountProvider);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text('dompetku', style: AppText.title.copyWith(color: AppColors.green, letterSpacing: -1)),
              ),
              Text(greetingOf(nickname), style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.lg),
        // Badge = draft catat otomatis + jatuh tempo ≤ 3 hari (PRD §6.3).
        BrutalIconButton(
          icon: const BrutalIcon(BrutalIcons.bell),
          label: count == 0 ? 'Notifikasi' : 'Notifikasi, $count baru',
          badge: count == 0 ? null : CountBadge(count),
          onPressed: () => openNotifSheet(context),
        ),
        const SizedBox(width: AppSpace.lg),
        Semantics(
          label: nickname == null ? 'Profil' : 'Profil ${nickname.trim()}',
          excludeSemantics: true,
          child: BrutalBox(
            width: AppSize.iconButton,
            height: AppSize.iconButton,
            color: AppColors.peach,
            radius: AppRadius.tile,
            border: AppStroke.medium,
            shadow: AppShadow.none,
            padding: EdgeInsets.zero,
            alignment: Alignment.center,
            child: initials == null
                ? const BrutalIcon(BrutalIcons.user)
                : Text(initials, style: AppText.body.copyWith(fontWeight: FontWeight.w900)),
          ),
        ),
      ],
    );
  }
}
