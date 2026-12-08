import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../home_controller.dart';

/// Header Beranda: logo "dompetku" + sapaan nama panggilan, tombol lonceng 44,
/// avatar inisial 44 peach.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nickname = ref.watch(nicknameProvider).valueOrNull;
    final initials = avatarInitialsOf(nickname);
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
        // Belum ada provider pengingat → tanpa badge angka (lihat laporan T-12).
        BrutalIconButton(
          icon: const BrutalIcon(BrutalIcons.bell),
          label: 'Notifikasi',
          onPressed: () => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Belum ada pengingat. Santai dulu!'))),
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
