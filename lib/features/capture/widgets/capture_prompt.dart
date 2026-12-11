import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../../home/widgets/notif_draft_card.dart';
import '../capture_prompt_controller.dart';

/// Pemasang kartu "Catat transaksi ini?" di shell aplikasi: setiap draft
/// baru dari clipboard / Share Sheet ditawarkan satu per satu sebagai
/// bottom sheet. Hanya terpasang di shell, jadi tidak pernah muncul di atas
/// layar PIN / intro (shell dilepas selama terkunci; antrean menunggu).
/// Share yang bukan transaksi → snackbar pesan dari CaptureService.
class CapturePromptHost extends ConsumerStatefulWidget {
  const CapturePromptHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<CapturePromptHost> createState() => _CapturePromptHostState();
}

class _CapturePromptHostState extends ConsumerState<CapturePromptHost> {
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    // Draft yang datang selama terkunci ditawarkan setelah shell tampil.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showMessages();
      _next();
    });
  }

  /// Tampilkan pesan Share yang menunggu (yang terakhir menimpa sebelumnya).
  void _showMessages() {
    if (!mounted) return;
    final messages = ref.read(captureMessageQueueProvider.notifier).takeAll();
    if (messages.isNotEmpty) showBrutalSnack(context, messages.last);
  }

  Future<void> _next() async {
    if (_showing || !mounted) return;
    final pending = ref.read(pendingNotifDraftsProvider).valueOrNull;
    if (pending == null) return;
    final view = ref.read(capturePromptQueueProvider.notifier).takeReady(pending);
    if (view == null) return;
    _showing = true;
    final hostContext = context;
    void message(String m) {
      if (hostContext.mounted) showBrutalSnack(hostContext, m);
    }

    await showBrutalSheet<void>(
      context,
      (_) => CapturePromptSheet(view: view, onMessage: message),
      useRootNavigator: true,
    );
    _showing = false;
    // Antrean berikutnya (mis. beberapa share beruntun).
    if (mounted) WidgetsBinding.instance.addPostFrameCallback((_) => _next());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(capturePromptQueueProvider, (_, queue) {
      if (queue.isNotEmpty) _next();
    });
    // Draft baru masuk DB setelah id dipancarkan → coba lagi saat daftar berubah.
    ref.listen(pendingNotifDraftsProvider, (_, __) => _next());
    ref.listen(captureMessageQueueProvider, (_, queue) {
      if (queue.isNotEmpty) _showMessages();
    });
    return widget.child;
  }
}

/// Sheet "Catat transaksi ini?": kartu draft yang sama dengan Beranda
/// (nominal, jenis, lawan transaksi, sumber) + pilihan dompet kalau draft
/// belum punya dompet. Tertutup sendiri setelah Simpan / Abaikan.
class CapturePromptSheet extends StatelessWidget {
  const CapturePromptSheet({super.key, required this.view, required this.onMessage});

  final NotifDraftView view;
  final ValueChanged<String> onMessage;

  static const title = 'Catat transaksi ini?';

  @override
  Widget build(BuildContext context) {
    return BrutalSheet(
      title: title,
      children: [
        NotifDraftCard(
          key: ValueKey('prompt-draft-${view.id}'),
          view: view,
          pickWallet: true,
          onMessage: onMessage,
          onDone: () {
            // Tutup hanya kalau sheet ini masih paling atas.
            if (context.mounted && (ModalRoute.of(context)?.isCurrent ?? false)) Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
