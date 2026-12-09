import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../services/pin_service.dart';
import 'pin_controller.dart';
import 'widgets/pin_boxes.dart';
import 'widgets/pin_done_panel.dart';
import 'widgets/pin_header.dart';
import 'widgets/pin_prompt.dart';

/// Layar PIN (PRD §6.2): buat PIN (2× konfirmasi) kalau belum ada, kalau
/// sudah ada minta PIN / sidik jari. Semua logika di [PinController].
class PinScreen extends ConsumerWidget {
  const PinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(pinControllerProvider.select((s) => s.goTo), (_, target) {
      if (target != null) context.go(target);
    });
    final state = ref.watch(pinControllerProvider);
    final controller = ref.read(pinControllerProvider.notifier);
    final confirming = state.phase == PinPhase.confirm;

    return PopScope(
      // Kunci tidak bisa dilewati dengan tombol back. Saat konfirmasi,
      // back = ulang dari ketik pertama.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.restartCreate();
      },
      child: Scaffold(
        body: SafeArea(
          child: state.phase == PinPhase.loading && !state.failed
              ? const SizedBox.expand()
              : CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: AppSpace.screen,
                        child: _PinBody(state: state, controller: controller, confirming: confirming),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _PinBody extends StatelessWidget {
  const _PinBody({required this.state, required this.controller, required this.confirming});

  final PinState state;
  final PinController controller;
  final bool confirming;

  String? get _step => switch (state.phase) {
        PinPhase.create => 'LANGKAH 1/2',
        PinPhase.confirm => 'LANGKAH 2/2',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final done = state.phase == PinPhase.created;
    // Gagal baca status PIN di awal: belum tahu buat/buka → cuma Coba lagi.
    final initFailed = state.phase == PinPhase.loading;
    final mood = done
        ? DompiMood.celebrate
        : state.isLocked || state.failed
            ? DompiMood.panic
            : DompiMood.happy;
    return Column(
      children: [
        PinHeader(step: _step, onBack: confirming ? controller.restartCreate : null),
        const SizedBox(height: AppSpace.section),
        DompiMascot(
          mood: mood,
          size: done ? AppSize.dompiPinDone : AppSize.dompiPin,
          excludeFromSemantics: !done,
        ),
        const SizedBox(height: AppSpace.section),
        PinPrompt(state: state),
        const SizedBox(height: AppSpace.section),
        if (!initFailed)
          PinBoxes(
            filled: state.entered.length,
            length: PinService.pinLength,
            done: done,
            shakeTick: state.shakeTick,
          ),
        const Spacer(),
        const SizedBox(height: AppSpace.section),
        if (state.failed)
          Padding(
            padding: EdgeInsets.only(bottom: initFailed ? 0 : AppSpace.section),
            child: BrutalButton(
              label: 'Coba lagi',
              variant: BrutalButtonVariant.yellow,
              size: initFailed ? BrutalButtonSize.large : BrutalButtonSize.small,
              expand: initFailed,
              onPressed: controller.retry,
            ),
          ),
        if (initFailed)
          const SizedBox.shrink()
        else if (done)
          PinDonePanel(
            offer: state.bioOffer,
            onAnswer: controller.answerBiometric,
            onEnter: controller.enterApp,
          )
        else
          Keypad(
            mode: KeypadMode.pin,
            enabled: !state.isLocked,
            onDigits: controller.input,
            onBackspace: controller.backspace,
            onBiometric: state.showBiometric && state.phase == PinPhase.unlock ? controller.tryBiometric : null,
          ),
      ],
    );
  }
}
