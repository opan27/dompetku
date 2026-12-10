import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import 'saved_controller.dart';
import 'widgets/confetti_rain.dart';
import 'widgets/saved_progress_card.dart';
import 'widgets/saved_summary_card.dart';

/// Tersimpan (PRD §6.5, docs/design/07-tersimpan.html): muncul setelah
/// transaksi baru disimpan (`/saved?id=12`). Otomatis kembali ke Beranda
/// setelah [AppDuration.savedAutoBack] kalau layar tidak disentuh; sentuhan
/// apa pun membatalkan hitung mundur; pembaca layar aktif = tanpa hitung
/// mundur. Back sistem → Beranda.
class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key, required this.txId});

  final int txId;

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  Timer? _timer;
  late int _secondsLeft = AppDuration.savedAutoBack.inSeconds;
  bool _left = false;

  bool _started = false;

  bool get _counting => _timer != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pembaca layar aktif: jangan auto-kembali (pengguna butuh waktu membaca
    // dan tidak bisa membatalkan dengan sentuhan biasa).
    if (MediaQuery.accessibleNavigationOf(context)) {
      _started = true; // jangan mulai belakangan walau pembaca layar dimatikan
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (_started) return;
    _started = true;
    _timer = Timer.periodic(AppDuration.savedTick, (_) {
      if (!mounted) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) {
        _stopCountdown();
        _goHome();
      }
    });
  }

  void _stopCountdown() {
    if (!_counting) return;
    _timer?.cancel();
    _timer = null;
    if (mounted) setState(() {});
  }

  void _goHome() {
    if (_left || !mounted) return;
    _left = true;
    leaveSavedToHome(context);
  }

  void _addAgain() {
    if (_left) return;
    _left = true;
    openAddAgain(context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = !MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: AppColors.yellow,
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _goHome();
        },
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _stopCountdown(),
          child: Stack(
            children: [
              if (motion) const Positioned.fill(child: ConfettiRain()),
              SafeArea(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: AppSize.savedTextScaleMax,
                  child: Padding(
                    padding: AppSpace.screen,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _SavedBody(txId: widget.txId)),
                        const SizedBox(height: AppSpace.xl),
                        // Ruang tetap dijaga, tapi teks yang tak tampil tidak dibacakan.
                        Visibility(
                          visible: _counting,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: Text(
                            'Balik ke beranda dalam $_secondsLeft detik',
                            key: const Key('saved-countdown'),
                            style: AppText.meta,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: AppSpace.md),
                        Row(
                          children: [
                            Expanded(
                              child: BrutalButton(
                                label: 'Catat lagi',
                                variant: BrutalButtonVariant.white,
                                size: BrutalButtonSize.pair,
                                singleLine: true,
                                onPressed: _addAgain,
                              ),
                            ),
                            const SizedBox(width: AppSpace.xl),
                            Expanded(
                              child: BrutalButton(
                                label: 'Ke beranda',
                                size: BrutalButtonSize.pair,
                                singleLine: true,
                                onPressed: _goHome,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dompi (mengecil kalau ruang sempit) + judul + kartu ringkasan & progress.
class _SavedBody extends ConsumerWidget {
  const _SavedBody({required this.txId});

  final int txId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(savedSummaryProvider(txId)).valueOrNull;
    final budget = ref.watch(savedBudgetProvider(txId));
    final streak = ref.watch(streakProvider).valueOrNull;
    const gap = SizedBox(height: AppSpace.xxl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: LayoutBuilder(builder: (context, box) {
            final size = math.min(AppSize.dompiCelebrate, box.maxHeight);
            if (size < AppSize.dompiSavedMin) return const SizedBox.shrink();
            return Center(child: DompiMascot(mood: DompiMood.celebrate, size: size));
          }),
        ),
        Semantics(
          header: true,
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Tersimpan!', style: AppText.display, maxLines: 1),
          ),
        ),
        if (summary != null) ...[
          gap,
          SavedSummaryCard(summary: summary),
        ],
        if (streak != null) ...[
          gap,
          SavedProgressCard(budget: budget, streak: streak),
        ],
      ],
    );
  }
}
