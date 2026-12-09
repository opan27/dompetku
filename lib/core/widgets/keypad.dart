import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_pressable.dart';

/// Jenis keypad.
enum KeypadMode {
  /// 1–9, `000`, 0, ⌫ — untuk nominal (Catat).
  amount,

  /// 1–9, [kosong / sidik jari], 0, ⌫ — untuk PIN.
  pin,
}

/// Batas digit nominal (PRD §6.4).
const kMaxAmountDigits = 11;

/// Tambah digit ke nominal [amount] (int rupiah). [digits] = '0'..'9' atau '000'.
/// Digit yang membuat nominal melebihi [maxDigits] diabaikan.
int applyAmountDigits(int amount, String digits, {int maxDigits = kMaxAmountDigits}) {
  if (amount == 0) {
    final v = int.parse(digits);
    return v.toString().length > maxDigits ? amount : v;
  }
  final next = '$amount$digits';
  return next.length > maxDigits ? amount : int.parse(next);
}

/// Hapus digit terakhir dari nominal.
int removeAmountDigit(int amount) => amount ~/ 10;

/// Tinggi tata letak satu baris keypad untuk tombol setinggi [keyHeight]
/// (minimal area sentuh 44).
double keypadRowHeight(double keyHeight) => keyHeight < AppSize.minTouch ? AppSize.minTouch : keyHeight;

/// Keypad grid 3 kolom bergaya kartun. Tombol putih (⌫ peach), bayangan M,
/// efek kepencet. Logika nominal ada di [applyAmountDigits]/[removeAmountDigit].
class Keypad extends StatelessWidget {
  const Keypad({
    super.key,
    required this.onDigits,
    required this.onBackspace,
    this.mode = KeypadMode.amount,
    this.onBiometric,
    this.keyHeight,
    this.gap,
    this.enabled = true,
  });

  /// Dipanggil dengan '0'..'9' atau '000'.
  final ValueChanged<String> onDigits;
  final VoidCallback onBackspace;
  final KeypadMode mode;

  /// Mode PIN: kalau diisi, slot kiri bawah jadi tombol sidik jari.
  final VoidCallback? onBiometric;

  /// Default 48 (amount) / 58 (pin).
  final double? keyHeight;

  /// Jarak antar tombol. Default 8 (amount) / 10 (pin).
  final double? gap;

  /// `false` = angka & ⌫ nonaktif (mis. PIN dikunci). Tombol sidik jari
  /// tetap mengikuti [onBiometric].
  final bool enabled;

  bool get _pin => mode == KeypadMode.pin;

  @override
  Widget build(BuildContext context) {
    final h = keyHeight ?? (_pin ? AppSize.keyPin : AppSize.keyAmount);
    final gap = this.gap ?? (_pin ? AppSpace.lg : AppSpace.md);
    // Tinggi baris dikunci (≥ area sentuh 44) supaya tinggi tombol yang
    // berubah (mis. keypad Catat menyesuaikan layar) tidak membuat overflow.
    final rowH = keypadRowHeight(h);
    const digits = ['1', '2', '3', '4', '5', '6', '7', '8', '9'];
    final keys = <Widget>[
      for (final d in digits) _digit(d, h),
      _pin ? _bioOrEmpty(h) : _digit('000', h),
      _digit('0', h),
      _key(
        h,
        color: AppColors.peach,
        label: 'Hapus',
        onPressed: enabled ? onBackspace : null,
        child: const Icon(Icons.backspace_outlined, color: AppColors.ink, size: AppSize.iconLarge),
      ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < 4; r++) ...[
          if (r > 0) SizedBox(height: gap),
          Row(children: [
            for (var c = 0; c < 3; c++) ...[
              if (c > 0) SizedBox(width: gap),
              Expanded(child: SizedBox(height: rowH, child: keys[r * 3 + c])),
            ],
          ]),
        ],
      ],
    );
  }

  Widget _digit(String d, double h) => _key(
        h,
        label: d,
        onPressed: enabled ? () => onDigits(d) : null,
        child: Text(d, style: _pin ? AppText.keyLarge : AppText.key),
      );

  Widget _bioOrEmpty(double h) {
    if (onBiometric == null) return SizedBox(height: h);
    return _key(
      h,
      color: AppColors.mint,
      label: 'Buka pakai sidik jari',
      tooltip: 'Buka pakai sidik jari',
      onPressed: onBiometric,
      child: const Icon(Icons.fingerprint, color: AppColors.ink, size: AppSize.iconLarge),
    );
  }

  Widget _key(
    double h, {
    required String label,
    required VoidCallback? onPressed,
    required Widget child,
    Color color = AppColors.surface,
    String? tooltip,
  }) =>
      BrutalPressable(
        onPressed: onPressed,
        color: color,
        height: h,
        width: double.infinity,
        radius: _pin ? AppRadius.button : AppRadius.tile,
        border: AppStroke.medium,
        shadow: AppShadow.m,
        semanticLabel: label,
        tooltip: tooltip ?? (label == 'Hapus' ? 'Hapus' : null),
        child: child,
      );
}
