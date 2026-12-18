import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart' show Category;
import '../../../data/providers.dart' show WalletWithBalance;

/// Pilih kategori pengeluaran dari daftar lengkap (tahan chip kategori).
Future<int?> pickReceiptCategory(BuildContext context, List<Category> categories, int? selected) =>
    showBrutalSheet<int>(
      context,
      (context) => BrutalSheet(
        title: 'Kategori item',
        children: [
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.md,
            children: [
              for (final c in categories)
                BrutalChip(
                  label: c.name,
                  color: colorFromHex(c.color),
                  selected: c.id == selected,
                  onTap: () => Navigator.of(context).pop(c.id),
                ),
            ],
          ),
        ],
      ),
    );

/// Pilih orang untuk split: "Saya", nama dari daftar piutang, atau nama
/// baru. Hasil `''` = untuk Saya; null = batal.
Future<String?> pickReceiptPerson(BuildContext context, List<String> names, String? current) =>
    showBrutalSheet<String>(context, (_) => _PersonSheet(names: names, current: current));

class _PersonSheet extends StatefulWidget {
  const _PersonSheet({required this.names, required this.current});

  final List<String> names;
  final String? current;

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final n = _name.text.trim();
    if (n.isNotEmpty) Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.current?.toLowerCase();
    return BrutalSheet(
      title: 'Item ini buat siapa?',
      children: [
        const Text('Bagian orang lain jadi piutang di Utang & Piutang.', style: AppText.caption),
        const SizedBox(height: AppSpace.xl),
        Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.md,
          children: [
            BrutalChip(label: 'Saya', selected: cur == null, onTap: () => Navigator.of(context).pop('')),
            for (final n in widget.names)
              BrutalChip(label: n, selected: n.toLowerCase() == cur, onTap: () => Navigator.of(context).pop(n)),
          ],
        ),
        const SizedBox(height: AppSpace.section),
        BrutalTextField(
          label: 'Atau ketik nama baru',
          hint: 'mis. Andi',
          controller: _name,
          textCapitalization: TextCapitalization.words,
          maxLength: AppSize.debtPersonMaxLength,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSpace.section),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _name,
          builder: (_, v, __) => BrutalButton(
            label: 'Pakai nama ini',
            size: BrutalButtonSize.medium,
            onPressed: v.text.trim().isEmpty ? null : _submit,
          ),
        ),
      ],
    );
  }
}

/// Pilih dompet sumber pembayaran.
Future<int?> pickReceiptWallet(BuildContext context, List<WalletWithBalance> wallets, int selected) =>
    showBrutalSheet<int>(
      context,
      (context) => BrutalSheet(
        title: 'Bayar pakai dompet apa?',
        children: [
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.md,
            children: [
              for (final w in wallets)
                BrutalChip(
                  label: w.wallet.name,
                  selected: w.id == selected,
                  onTap: () => Navigator.of(context).pop(w.id),
                ),
            ],
          ),
        ],
      ),
    );
