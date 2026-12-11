import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data_wipe_controller.dart';

/// Buka sheet konfirmasi "Hapus semua data". Kalau jadi dihapus, app
/// kembali ke alur instalasi baru (Intro → nama → Buat PIN).
Future<void> openWipeDataSheet(BuildContext context) async {
  // Ambil controller sebelum await: layar Akun ikut hilang saat dialihkan.
  final controller = ProviderScope.containerOf(context, listen: false).read(dataWipeControllerProvider);
  final wiped = await showBrutalSheet<bool>(context, (_) => const WipeDataSheet(), useRootNavigator: true);
  if (wiped == true) controller.restartFresh();
}

/// Peringatan + kolom ketik `HAPUS`. Tombol hapus nonaktif sampai teksnya
/// persis `HAPUS`. Pop `true` setelah data dihapus.
class WipeDataSheet extends ConsumerStatefulWidget {
  const WipeDataSheet({super.key});

  @override
  ConsumerState<WipeDataSheet> createState() => _WipeDataSheetState();
}

class _WipeDataSheetState extends ConsumerState<WipeDataSheet> {
  String _text = '';
  bool _busy = false;
  String? _error;

  Future<void> _wipe() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final failed = await ref.read(dataWipeControllerProvider).wipe();
    if (!mounted) return;
    if (wipeBlocked(failed)) {
      // Data/PIN masih ada → jangan ke Intro; tetap di sini, bisa coba lagi.
      setState(() {
        _busy = false;
        _error = wipeFailedMessage;
      });
      showOverlaySnack(context, wipeFailedMessage);
      return;
    }
    // Overlay root: tetap tampil setelah sheet ditutup & dialihkan ke Intro.
    if (failed.isNotEmpty) showOverlaySnack(context, wipePartialMessage, duration: AppDuration.undo);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final ready = canConfirmWipe(_text) && !_busy;
    return PopScope(
      canPop: !_busy,
      child: BrutalSheet(
        title: 'Hapus semua data?',
        children: [
          const BrutalBox(
            key: Key('wipe-warning'),
            color: AppColors.peach,
            radius: AppRadius.tile,
            border: AppStroke.medium,
            shadow: AppShadow.none,
            child: Text(
              'Semua catatan, PIN & pengaturan hilang dari HP ini. Nggak bisa dibatalkan, backup dulu ya.',
              style: AppText.bodyMed,
            ),
          ),
          const SizedBox(height: AppSpace.section),
          BrutalTextField(
            key: const Key('wipe-field'),
            label: 'Ketik $wipeConfirmWord buat lanjut',
            hint: wipeConfirmWord,
            enabled: !_busy,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onChanged: (v) => setState(() => _text = v),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.lg),
            Semantics(
              liveRegion: true,
              child: Text(_error!,
                  key: const Key('wipe-error'), style: AppText.hint.copyWith(color: AppColors.redText)),
            ),
          ],
          const SizedBox(height: AppSpace.big),
          BrutalButton(
            key: const Key('wipe-confirm'),
            label: _busy ? 'Lagi dihapus…' : 'Hapus semua',
            variant: BrutalButtonVariant.danger,
            size: BrutalButtonSize.medium,
            onPressed: ready ? _wipe : null,
          ),
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: 'Batal',
            variant: BrutalButtonVariant.white,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}
