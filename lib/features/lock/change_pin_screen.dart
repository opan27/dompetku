import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../services/pin_service.dart';
import 'change_pin_controller.dart';
import 'widgets/pin_boxes.dart';
import 'widgets/pin_header.dart';
import 'widgets/pin_prompt.dart';

/// Ubah PIN dari Akun (PRD §6.11): PIN lama → PIN baru → konfirmasi.
/// Memakai komponen layar PIN (kotak, keypad, judul). Berhasil → pop dengan
/// pesan snackbar ([ChangePinMessages.saved]). Logika di [ChangePinController].
class ChangePinScreen extends ConsumerWidget {
  const ChangePinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(changePinControllerProvider.select((s) => s.saved), (_, saved) {
      if (saved) Navigator.of(context).pop(ChangePinMessages.saved);
    });
    final state = ref.watch(changePinControllerProvider);
    final controller = ref.read(changePinControllerProvider.notifier);
    void back() {
      if (controller.back()) Navigator.of(context).pop();
    }

    return PopScope(
      // Tahap PIN baru / konfirmasi: back = mundur satu tahap.
      canPop: state.phase == ChangePinPhase.current && !state.checking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.back();
      },
      child: Scaffold(
        body: SafeArea(
          // HP pendek: Dompi disembunyikan & tombol keypad lebih pendek
          // supaya keypad utuh tanpa gulir.
          child: LayoutBuilder(
            builder: (context, box) {
              final compact = box.maxHeight < AppSize.pinCompactHeight;
              return CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: AppSpace.screen,
                      child: Column(
                        children: [
                          PinHeader(step: state.stepLabel, backLabel: _backLabel(state.phase), onBack: back),
                          const SizedBox(height: AppSpace.section),
                          if (!compact) ...[
                            DompiMascot(
                              mood: state.isError ? DompiMood.panic : DompiMood.happy,
                              size: AppSize.dompiPin,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(height: AppSpace.section),
                          ],
                          PinPromptText(
                            title: state.title,
                            sub: state.sub,
                            error: state.isError && (state.message != null || state.isLocked),
                          ),
                          const SizedBox(height: AppSpace.section),
                          PinBoxes(
                              filled: state.entered.length, length: PinService.pinLength, shakeTick: state.shakeTick),
                          const Spacer(),
                          const SizedBox(height: AppSpace.section),
                          Keypad(
                            mode: KeypadMode.pin,
                            keyHeight: compact ? AppSize.keyAmount : null,
                            enabled: state.canType,
                            onDigits: controller.input,
                            onBackspace: controller.backspace,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static String _backLabel(ChangePinPhase phase) => switch (phase) {
        ChangePinPhase.current => 'Batal ubah PIN',
        ChangePinPhase.create => 'Kembali ke PIN lama',
        ChangePinPhase.confirm => 'Ulangi PIN baru',
      };
}
