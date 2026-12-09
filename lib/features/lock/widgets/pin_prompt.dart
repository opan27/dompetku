import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../pin_controller.dart';

/// Judul 28/900 + sub 15/600 sesuai tahap. Sub diumumkan pembaca layar
/// (liveRegion) supaya error & hitung mundur terdengar.
class PinPrompt extends StatelessWidget {
  const PinPrompt({super.key, required this.state});

  final PinState state;

  static String titleFor(PinState s) => switch (s.phase) {
        PinPhase.loading => s.failed ? 'Kunci lagi ngadat' : '',
        PinPhase.create => 'Bikin PIN dulu, yuk',
        PinPhase.confirm => 'Ketik sekali lagi',
        PinPhase.created => 'PIN aman tersimpan!',
        PinPhase.unlock => s.isLocked ? 'Tunggu sebentar, ya' : 'Masukkan PIN',
      };

  static String subFor(PinState s) {
    if (s.isLocked) return 'Kebanyakan salah. Coba lagi dalam ${s.secondsLeft} detik.';
    if (s.checking) return s.phase == PinPhase.unlock ? 'Lagi dicek…' : 'Lagi disimpan…';
    if (s.message != null) return s.message!;
    return switch (s.phase) {
      PinPhase.loading => '',
      PinPhase.create => '6 angka biar cuma kamu yang bisa buka.',
      PinPhase.confirm => 'Biar yakin nggak salah ketik.',
      PinPhase.created => 'Dompi bakal jagain dompetmu.',
      PinPhase.unlock => 'Halo lagi! Dompi udah nungguin.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final error = state.isError && (state.message != null || state.isLocked);
    return Column(
      children: [
        Semantics(
          header: true,
          child: Text(titleFor(state), style: AppText.titleLarge, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpace.sm),
        Semantics(
          liveRegion: true,
          child: Text(
            subFor(state),
            style: AppText.bodyMed.copyWith(color: error ? AppColors.redText : AppColors.ink),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
