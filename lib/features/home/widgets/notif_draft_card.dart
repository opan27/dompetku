import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../home_controller.dart';
import '../home_drafts_controller.dart';
import 'draft_edit_sheet.dart';
import 'notif_sheet.dart';

/// Kartu konfirmasi catat otomatis di Beranda (PRD §6.3, §7.1): draft
/// terbaru + tautan "+N lagi" (buka sheet notifikasi). Kosong = tidak tampil.
class HomeDraftsSection extends ConsumerWidget {
  const HomeDraftsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drafts = ref.watch(pendingNotifDraftsProvider).valueOrNull ?? const <NotifDraftView>[];
    if (drafts.isEmpty) return const SizedBox.shrink();
    final more = drafts.length - 1;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NotifDraftCard(
            key: ValueKey('draft-${drafts.first.id}'),
            view: drafts.first,
            // Context bagian ini tetap ada walau kartunya hilang setelah disimpan.
            onMessage: (m) => context.mounted ? showBrutalSnack(context, m) : null,
          ),
          if (more > 0)
            Align(
              alignment: Alignment.centerRight,
              child: BrutalLink(
                label: '+$more lagi',
                semanticLabel: 'Lihat $more catatan otomatis lainnya',
                onTap: () => openNotifSheet(context),
              ),
            ),
        ],
      ),
    );
  }
}

/// Satu draft: badge AUTO, "Pemasukan Rp 150.000 dari X", tebakan kategori,
/// dompet & waktu, lalu tombol Simpan / Ubah / Abaikan.
///
/// Setelah Simpan/Abaikan kartunya langsung hilang (draft bukan pending
/// lagi), jadi pesan hasil dikirim lewat [onMessage] milik induk yang tetap
/// terpasang.
class NotifDraftCard extends ConsumerWidget {
  const NotifDraftCard({super.key, required this.view, required this.onMessage});

  final NotifDraftView view;
  final ValueChanged<String> onMessage;

  static const savedMessage = 'Tersimpan! Ada label AUTO di riwayat.';
  static const dismissedMessage = 'Oke, notifikasi ini diabaikan.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(homeHiddenProvider);
    final today = ref.watch(todayProvider);
    final category = view.category;
    return BrutalBox(
      shadow: AppShadow.l,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(children: [
            BrutalChip(label: 'AUTO', color: AppColors.yellow, size: BrutalChipSize.tiny),
            SizedBox(width: AppSpace.md),
            Expanded(
              child: Text('Dari notifikasi', style: AppText.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ]),
          const SizedBox(height: AppSpace.md),
          Text(draftHeadline(view, hidden: hidden), style: AppText.body, maxLines: 3, overflow: TextOverflow.ellipsis),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              BrutalChip(
                label: draftCategoryLabel(view),
                color: category == null ? AppColors.peach : colorFromHex(category.color),
              ),
              Text(draftMeta(view, today), style: AppText.meta),
            ],
          ),
          const SizedBox(height: AppSpace.xl),
          Row(children: [
            Expanded(
              child: BrutalButton(
                label: 'Simpan',
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: () => _save(context, ref),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: BrutalButton(
                label: 'Ubah',
                variant: BrutalButtonVariant.white,
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: () => _edit(context),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: BrutalButton(
                label: 'Abaikan',
                variant: BrutalButtonVariant.danger,
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: () => _dismiss(context, ref),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  /// 1 ketukan; kategori/dompet belum ada → buka Ubah.
  Future<void> _save(BuildContext context, WidgetRef ref) async {
    if (!draftReady(view)) return _edit(context);
    final error = await ref.read(homeDraftActionsProvider).confirm(view.id);
    onMessage(error ?? savedMessage);
  }

  Future<void> _edit(BuildContext context) async {
    final saved = await showBrutalSheet<bool>(context, (_) => DraftEditSheet(view: view), useRootNavigator: true);
    if (saved == true) onMessage(savedMessage);
  }

  /// Abaikan langsung tanpa konfirmasi (draft tidak bisa dikembalikan, tapi
  /// tidak ada data yang hilang: transaksinya memang belum dicatat).
  Future<void> _dismiss(BuildContext context, WidgetRef ref) async {
    final error = await ref.read(homeDraftActionsProvider).dismiss(view.id);
    onMessage(error ?? dismissedMessage);
  }
}
