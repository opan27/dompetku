import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Nama item yang bisa diedit langsung (tanpa kotak).
class ReviewNameField extends StatefulWidget {
  const ReviewNameField({super.key, required this.name, required this.onChanged});

  final String name;
  final ValueChanged<String> onChanged;

  @override
  State<ReviewNameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<ReviewNameField> {
  late final _c = TextEditingController(text: widget.name);

  @override
  void didUpdateWidget(ReviewNameField old) {
    super.didUpdateWidget(old);
    if (widget.name != _c.text) _c.text = widget.name;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Nama item',
        child: TextField(
          controller: _c,
          onChanged: widget.onChanged,
          style: AppText.itemName,
          cursorColor: AppColors.ink,
          maxLines: null,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(AppSize.receiptItemNameMaxLength)],
          decoration: InputDecoration.collapsed(
            hintText: 'Nama item',
            hintStyle: AppText.itemName.copyWith(color: AppColors.muted),
          ),
        ),
      );
}

/// Harga (total baris) yang bisa diedit langsung: "Rp" + angka bertitik.
/// Item ragu diberi garis bawah oranye tebal.
class ReviewAmountField extends StatefulWidget {
  const ReviewAmountField({super.key, required this.amount, required this.low, required this.label, required this.onChanged});

  final int amount;
  final bool low;
  final String label;
  final ValueChanged<int> onChanged;

  @override
  State<ReviewAmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<ReviewAmountField> {
  late final _c = TextEditingController(text: _text(widget.amount));

  static String _text(int v) => v == 0 ? '' : ribuan(v);
  static int _parse(String s) => int.tryParse(s.replaceAll('.', '')) ?? 0;

  @override
  void didUpdateWidget(ReviewAmountField old) {
    super.didUpdateWidget(old);
    if (_parse(_c.text) != widget.amount) _c.text = _text(widget.amount);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final underline = widget.low
        ? const UnderlineInputBorder(borderSide: BorderSide(color: AppColors.orange, width: AppStroke.lowConfidence))
        : InputBorder.none;
    return Semantics(
      label: 'Harga ${widget.label}${widget.low ? ', perlu dicek' : ''}',
      child: IntrinsicWidth(
        child: TextField(
          controller: _c,
          onChanged: (s) => widget.onChanged(_parse(s)),
          style: AppText.itemAmount,
          textAlign: TextAlign.end,
          cursorColor: AppColors.ink,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(kMaxAmountDigits), const _Thousands()],
          decoration: InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.only(bottom: widget.low ? AppSpace.line : 0),
            prefixText: 'Rp ',
            prefixStyle: AppText.itemAmount,
            hintText: '0',
            hintStyle: AppText.itemAmount.copyWith(color: AppColors.muted),
            border: underline,
            enabledBorder: underline,
            focusedBorder: underline,
          ),
        ),
      ),
    );
  }
}

/// Format angka bertitik ribuan saat diketik ("12900" → "12.900").
class _Thousands extends TextInputFormatter {
  const _Thousands();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final v = int.tryParse(digits);
    final text = v == null || v == 0 ? '' : ribuan(v);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
