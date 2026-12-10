import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../home_controller.dart';
import '../home_drafts_controller.dart';
import 'notif_draft_card.dart';

/// Buka sheet notifikasi (lonceng Beranda / "+N lagi").
Future<void> openNotifSheet(BuildContext context) =>
    showBrutalSheet<void>(context, (_) => const NotifSheet(), useRootNavigator: true);

/// Sheet notifikasi: draft catat otomatis yang menunggu konfirmasi + item
/// jatuh tempo ≤ 3 hari. Realtime: draft yang disimpan/diabaikan langsung
/// hilang dari daftar.
class NotifSheet extends ConsumerWidget {
  const NotifSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = ref.watch(pendingNotifDraftsProvider).valueOrNull ?? const <NotifDraftView>[];
    final due = ref.watch(homeDueSoonProvider);
    void message(String m) {
      if (context.mounted) showBrutalSnack(context, m);
    }

    return BrutalSheet(
      title: 'Notifikasi',
      children: [
        if (drafts.isEmpty && due.isEmpty)
          const Row(children: [
            DompiMascot(size: AppSize.dompiMini),
            SizedBox(width: AppSpace.xl),
            Expanded(child: SpeechBubble(text: 'Belum ada pengingat. Santai dulu!')),
          ]),
        if (drafts.isNotEmpty) ...[
          Semantics(header: true, child: Text('NUNGGU KONFIRMASI (${drafts.length})', style: AppText.groupTitle)),
          const SizedBox(height: AppSpace.md),
          for (final (i, d) in drafts.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.section),
            NotifDraftCard(key: ValueKey('sheet-draft-${d.id}'), view: d, onMessage: message),
          ],
        ],
        if (due.isNotEmpty) ...[
          if (drafts.isNotEmpty) const SizedBox(height: AppSpace.huge),
          const _DueGroup(),
        ],
      ],
    );
  }
}

/// Daftar jatuh tempo dekat: judul, nominal, "Besok" / "Lewat 2 hari".
class _DueGroup extends ConsumerWidget {
  const _DueGroup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(homeDueSoonProvider);
    final today = ref.watch(todayProvider);
    final hidden = ref.watch(homeHiddenProvider);
    return BrutalMenuGroup(
      title: 'JATUH TEMPO',
      children: [
        for (final d in due)
          BrutalMenuRow(
            key: ValueKey('due-${d.key}'),
            icon: switch (d.kind) {
              DueKind.bill => BrutalIcons.bill,
              DueKind.debt => BrutalIcons.user,
              DueKind.paylater => BrutalIcons.wallet,
            },
            iconColor: daysUntil(d.dueDate, today) <= 0 ? AppColors.peach : AppColors.butter,
            label: d.title,
            sub: '${hidden ? hiddenRupiah : rupiah(d.amount)} · ${dueWhenLabel(d.dueDate, today)}',
          ),
      ],
    );
  }
}
