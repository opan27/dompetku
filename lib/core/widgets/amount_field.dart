import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';
import '../utils/format.dart';
import 'brutal_text_field.dart';
import 'keypad.dart' show kMaxAmountDigits;

/// Nominal (int rupiah) dari isian angka; kosong = 0.
int amountOf(TextEditingController c) => int.tryParse(c.text) ?? 0;

/// Isian nominal rupiah di sheet: angka saja (maks [kMaxAmountDigits] digit)
/// + keterangan "Jadi Rp …" yang ikut berubah.
class AmountField extends StatelessWidget {
  const AmountField({super.key, required this.label, required this.controller, this.onChanged});

  final String label;
  final TextEditingController controller;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        BrutalTextField(
          label: label,
          hint: '0',
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(kMaxAmountDigits),
          ],
          prefix: const Text('Rp', style: AppText.body),
          onChanged: (_) => onChanged?.call(),
        ),
        const SizedBox(height: AppSpace.sm),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, __, ___) => Text('Jadi ${rupiah(amountOf(controller))}', style: AppText.caption),
        ),
      ],
    );
  }
}

/// Pesan error merah di form sheet (dibacakan pembaca layar); kosong kalau null.
class SheetError extends StatelessWidget {
  const SheetError(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final m = message;
    if (m == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md),
      child: Semantics(liveRegion: true, child: Text(m, style: AppText.label.copyWith(color: AppColors.redText))),
    );
  }
}
