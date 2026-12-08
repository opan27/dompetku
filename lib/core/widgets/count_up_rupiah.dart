import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../utils/format.dart';

/// Pengganti nominal saat saldo disembunyikan (tombol mata Beranda).
const hiddenRupiah = 'Rp ••••••';

/// Nominal rupiah yang "naik" (count-up) dari 0 ke [value] saat pertama muncul,
/// lalu beranimasi dari nilai lama ke nilai baru saat data berubah.
/// 1.4 s easeOutCubic (DESIGN §2). Kalau sistem minta kurangi gerak, angka
/// langsung tampil final.
///
/// [hidden] `true` = tampil [hiddenRupiah]; pembaca layar juga tidak
/// mendengar nominalnya. Saat dibuka lagi, angka naik ulang dari 0.
class CountUpRupiah extends StatelessWidget {
  const CountUpRupiah({
    super.key,
    required this.value,
    this.style = AppText.amountL,
    this.hidden = false,
    this.duration = AppDuration.countUp,
    this.semanticPrefix,
  });

  /// Nominal rupiah (int).
  final int value;
  final TextStyle style;
  final bool hidden;
  final Duration duration;

  /// Awalan label pembaca layar, mis. "Total saldo".
  final String? semanticPrefix;

  String get _spoken {
    final amount = hidden ? 'disembunyikan' : rupiah(value);
    return semanticPrefix == null ? amount : '$semanticPrefix $amount';
  }

  @override
  Widget build(BuildContext context) {
    final tabular = style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final Widget text;
    if (hidden) {
      text = Text(hiddenRupiah, style: tabular, maxLines: 1);
    } else if (MediaQuery.disableAnimationsOf(context)) {
      text = Text(rupiah(value), style: tabular, maxLines: 1);
    } else {
      text = TweenAnimationBuilder<int>(
        tween: IntTween(begin: 0, end: value),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text(rupiah(v), style: tabular, maxLines: 1),
      );
    }
    // Label tetap (nilai akhir) supaya pembaca layar tidak membaca angka yang berjalan.
    return Semantics(
      container: true,
      label: _spoken,
      excludeSemantics: true,
      child: text,
    );
  }
}
