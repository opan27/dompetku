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

/// Satu draft: badge AUTO + sumber ("Dari notifikasi" / "Dari clipboard" /
/// "Dari Share"), "Pemasukan Rp 150.000 dari X", tebakan kategori, dompet &
/// waktu, lalu tombol Simpan / Ubah / Abaikan.
///
/// [pickWallet] = tampilkan pilihan dompet kalau draft belum punya dompet
/// (kartu "Catat transaksi ini?" untuk draft clipboard/share).
///
/// Setelah Simpan/Abaikan kartunya langsung hilang (draft bukan pending
/// lagi), jadi pesan hasil dikirim lewat [onMessage] milik induk yang tetap
/// terpasang. [onDone] dipanggil setelah draft tersimpan/diabaikan.
class NotifDraftCard extends ConsumerStatefulWidget {
  const NotifDraftCard({
    super.key,
    required this.view,
    required this.onMessage,
    this.pickWallet = false,
    this.onDone,
  });

  final NotifDraftView view;
  final ValueChanged<String> onMessage;
  final bool pickWallet;
  final VoidCallback? onDone;

  static const savedMessage = 'Tersimpan! Ada label AUTO di riwayat.';
  static const dismissedMessage = 'Oke, notifikasi ini diabaikan.';

  @override
  ConsumerState<NotifDraftCard> createState() => _NotifDraftCardState();
}

class _NotifDraftCardState extends ConsumerState<NotifDraftCard> {
  /// Dompet pilihan di kartu (hanya untuk draft tanpa dompet).
  int? _walletId;

  NotifDraftView get view => widget.view;

  @override
  Widget build(BuildContext context) {
    final hidden = ref.watch(homeHiddenProvider);
    final today = ref.watch(todayProvider);
    final category = view.category;
    final showWallets = widget.pickWallet && view.wallet == null;
    return BrutalBox(
      shadow: AppShadow.l,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            const BrutalChip(label: 'AUTO', color: AppColors.yellow, size: BrutalChipSize.tiny),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(draftSourceLabel(view), style: AppText.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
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
              if (!showWallets) Text(draftMeta(view, today), style: AppText.meta),
            ],
          ),
          if (showWallets) ...[
            const SizedBox(height: AppSpace.xl),
            const Text('Masuk ke dompet mana?', style: AppText.label),
            const SizedBox(height: AppSpace.sm),
            _WalletChoice(selected: _walletId, onPick: (id) => setState(() => _walletId = id)),
          ],
          const SizedBox(height: AppSpace.xl),
          Row(children: [
            Expanded(
              child: BrutalButton(
                label: 'Simpan',
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: _save,
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: BrutalButton(
                label: 'Ubah',
                variant: BrutalButtonVariant.white,
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: _edit,
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: BrutalButton(
                label: 'Abaikan',
                variant: BrutalButtonVariant.danger,
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: _dismiss,
              ),
            ),
          ]),
        ],
      ),
    );
  }

  /// 1 ketukan; kategori/dompet belum ada → buka Ubah.
  Future<void> _save() async {
    if (!draftReady(view, walletId: _walletId)) return _edit();
    final error = await ref.read(homeDraftActionsProvider).confirm(view.id, walletId: _walletId);
    widget.onMessage(error ?? NotifDraftCard.savedMessage);
    if (error == null) widget.onDone?.call();
  }

  Future<void> _edit() async {
    final saved = await showBrutalSheet<bool>(
      context,
      (_) => DraftEditSheet(view: view, initialWalletId: _walletId),
      useRootNavigator: true,
    );
    if (saved != true) return;
    widget.onMessage(NotifDraftCard.savedMessage);
    widget.onDone?.call();
  }

  /// Abaikan langsung tanpa konfirmasi (draft tidak bisa dikembalikan, tapi
  /// tidak ada data yang hilang: transaksinya memang belum dicatat).
  Future<void> _dismiss() async {
    final error = await ref.read(homeDraftActionsProvider).dismiss(view.id);
    widget.onMessage(error ?? draftDismissedMessage(view));
    if (error == null) widget.onDone?.call();
  }
}

/// Pilihan dompet aktif untuk draft tanpa dompet.
class _WalletChoice extends ConsumerWidget {
  const _WalletChoice({required this.selected, required this.onPick});

  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = ref.watch(walletsProvider).valueOrNull ?? const <WalletWithBalance>[];
    return DraftChoiceWrap(
      keyPrefix: 'card-wallet',
      items: [for (final w in wallets) (id: w.id, label: w.name)],
      selected: selected,
      empty: 'Belum ada dompet aktif.',
      onPick: onPick,
    );
  }
}
