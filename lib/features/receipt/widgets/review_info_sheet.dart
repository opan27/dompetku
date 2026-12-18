import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme.dart';
import '../../../core/utils/date.dart';
import '../../../core/widgets/widgets.dart';
import '../receipt_review_controller.dart';
import 'review_top.dart' show jamTitik;

/// Sheet "Ubah info struk": toko, tanggal, jam, metode bayar, diskon,
/// sakelar "PPN sudah termasuk" (mati → isian pajak muncul), dan TOTAL di
/// struk. null = batal.
Future<ReceiptInfo?> editReceiptInfo(BuildContext context, ReviewState state, DateTime today) =>
    showBrutalSheet<ReceiptInfo>(context, (_) => _InfoSheet(state: state, today: today));

class _InfoSheet extends StatefulWidget {
  const _InfoSheet({required this.state, required this.today});

  final ReviewState state;
  final DateTime today;

  @override
  State<_InfoSheet> createState() => _InfoSheetState();
}

class _InfoSheetState extends State<_InfoSheet> {
  late final d = widget.state.draft;
  late final _merchant = TextEditingController(text: d.merchant);
  late final _method = TextEditingController(text: d.paymentMethod ?? '');
  late final _discount = TextEditingController(text: d.discount == 0 ? '' : '${d.discount}');
  late final _tax = TextEditingController(text: d.tax == 0 ? '' : '${d.tax}');
  late final _total = TextEditingController(text: d.receiptTotal == null ? '' : '${d.receiptTotal}');
  late DateTime _at = d.purchasedAt;
  late bool _hasTime = widget.state.hasTime;
  late bool _taxIncluded = d.taxIncluded;

  @override
  void dispose() {
    for (final c in [_merchant, _method, _discount, _tax, _total]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final last = _at.isAfter(widget.today) ? _at : widget.today;
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('id'),
      initialDate: _at,
      firstDate: DateTime(2000),
      lastDate: last,
      helpText: 'Tanggal belanja',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null && mounted) {
      setState(() => _at = DateTime(picked.year, picked.month, picked.day, _at.hour, _at.minute));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
      helpText: 'Jam belanja',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _at = DateTime(_at.year, _at.month, _at.day, picked.hour, picked.minute);
        _hasTime = true;
      });
    }
  }

  void _save() {
    final total = _total.text.trim();
    Navigator.of(context).pop<ReceiptInfo>((
      merchant: _merchant.text,
      purchasedAt: _at,
      hasTime: _hasTime,
      paymentMethod: _method.text,
      discount: amountOf(_discount),
      taxIncluded: _taxIncluded,
      tax: amountOf(_tax),
      receiptTotal: total.isEmpty ? null : amountOf(_total),
    ));
  }

  static final _digits = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(kMaxAmountDigits)];

  Widget _money(String label, TextEditingController c) => BrutalTextField(
        label: label,
        hint: '0',
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: _digits,
        prefix: const Text('Rp', style: AppText.body),
      );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpace.xl);
    return BrutalSheet(
      title: 'Ubah info struk',
      children: [
        BrutalTextField(
          label: 'Nama toko',
          hint: 'mis. Minimarket Sejahtera',
          controller: _merchant,
          maxLength: AppSize.merchantMaxLength,
          textCapitalization: TextCapitalization.words,
        ),
        gap,
        Row(children: [
          Expanded(
            child: BrutalButton(
              label: tanggalSingkat(_at, withYear: true),
              semanticLabel: 'Tanggal belanja ${tanggalSingkat(_at, withYear: true)}. Ketuk buat ganti',
              variant: BrutalButtonVariant.white,
              size: BrutalButtonSize.small,
              singleLine: true,
              onPressed: _pickDate,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: BrutalButton(
              label: _hasTime ? jamTitik(_at) : 'Isi jam',
              semanticLabel: _hasTime ? 'Jam ${jamTitik(_at)}. Ketuk buat ganti' : 'Isi jam belanja',
              variant: BrutalButtonVariant.white,
              size: BrutalButtonSize.small,
              singleLine: true,
              onPressed: _pickTime,
            ),
          ),
        ]),
        gap,
        BrutalTextField(
          label: 'Metode bayar',
          hint: 'mis. TUNAI, QRIS, BCA',
          controller: _method,
          maxLength: AppSize.paymentMethodMaxLength,
          textCapitalization: TextCapitalization.characters,
        ),
        gap,
        _money('Diskon struk', _discount),
        gap,
        Row(children: [
          const Expanded(child: Text('PPN sudah termasuk di harga', style: AppText.label)),
          const SizedBox(width: AppSpace.md),
          BrutalToggle(
            key: const Key('review-tax-included'),
            value: _taxIncluded,
            semanticLabel: 'PPN sudah termasuk di harga',
            onChanged: (v) => setState(() => _taxIncluded = v),
          ),
        ]),
        if (!_taxIncluded) ...[gap, _money('Pajak & service', _tax)],
        gap,
        _money('TOTAL di struk (kosongkan kalau nggak ada)', _total),
        const SizedBox(height: AppSpace.section),
        BrutalButton(label: 'Pakai', size: BrutalButtonSize.medium, onPressed: _save),
      ],
    );
  }
}
