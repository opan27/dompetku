import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../wallets_controller.dart';
import 'paylater_fields.dart';
import 'wallet_flows.dart';

/// Form tambah / ubah dompet di bottom sheet: nama, jenis, saldo awal, warna.
/// Jenis Paylater: template siap pilih (dompet baru), "Utang awal" (disimpan
/// sebagai saldo awal minus), limit kredit opsional, tanggal jatuh tempo.
/// Mode ubah juga punya tombol arsip & hapus. Ditutup dengan pesan snackbar.
class WalletFormSheet extends ConsumerStatefulWidget {
  const WalletFormSheet({super.key, this.wallet});

  /// null = dompet baru.
  final WalletWithBalance? wallet;

  @override
  ConsumerState<WalletFormSheet> createState() => _WalletFormSheetState();
}

class _WalletFormSheetState extends ConsumerState<WalletFormSheet> {
  late final _name = TextEditingController(text: widget.wallet?.name ?? '');
  // Paylater: isian = utang awal (positif), disimpan sebagai saldo minus.
  late final _amount = TextEditingController(text: _initialText(widget.wallet?.wallet));
  late final _limit = TextEditingController(text: widget.wallet?.wallet.creditLimit?.toString() ?? '');
  late WalletKind _kind = widget.wallet?.wallet.kind ?? WalletKind.cash;
  late int? _dueDay = widget.wallet?.wallet.dueDay;
  late String _color = widget.wallet?.wallet.color ?? colorToHex(AppPalette.pastel.first);
  String? _error;
  bool _busy = false;

  Wallet? get _existing => widget.wallet?.wallet;
  bool get _paylater => _kind == WalletKind.paylater;
  int get _typed => int.tryParse(_amount.text) ?? 0;
  int get _initialBalance => _paylater ? -_typed : _typed;

  static String _initialText(Wallet? w) {
    final v = w?.initialBalance ?? 0;
    if (v == 0) return '';
    return '${w!.kind == WalletKind.paylater ? v.abs() : v}';
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _limit.dispose();
    super.dispose();
  }

  void _pickTemplate(WalletTemplate t) => setState(() {
        _name.text = t.name;
        _color = t.color;
        _error = null;
      });

  /// Jalankan aksi; tutup sheet dengan pesannya kalau ada.
  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final message = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) Navigator.of(context).pop(message);
  }

  Future<void> _save() async {
    final draft = WalletDraft(
      id: _existing?.id,
      name: _name.text,
      kind: _kind,
      initialBalance: _initialBalance,
      color: _color,
      creditLimit: _paylater && amountOf(_limit) > 0 ? amountOf(_limit) : null,
      dueDay: _paylater ? _dueDay : null,
    );
    setState(() => _busy = true);
    final error = await ref.read(walletsControllerProvider).save(draft);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      Navigator.of(context).pop(_existing == null ? 'Dompet ${draft.name.trim()} siap dipakai!' : 'Dompet disimpan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = _existing;
    return BrutalSheet(
      title: existing == null ? 'Tambah dompet' : 'Ubah dompet',
      children: [
        if (existing == null && _paylater) ...[
          PaylaterTemplatePicker(selectedName: _name.text, onPick: _pickTemplate),
          const SizedBox(height: AppSpace.section),
        ],
        BrutalTextField(
          label: 'Nama dompet',
          hint: 'Misal: BCA, GoPay, Celengan',
          controller: _name,
          maxLength: walletNameMaxLength,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _error = null),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.md),
          Semantics(liveRegion: true, child: Text(_error!, style: AppText.label.copyWith(color: AppColors.redText))),
        ],
        const SizedBox(height: AppSpace.section),
        const Text('Jenis', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final k in WalletKind.values)
            BrutalChip(label: walletKindLabel(k), selected: k == _kind, onTap: () => setState(() => _kind = k)),
        ]),
        const SizedBox(height: AppSpace.section),
        BrutalTextField(
          label: _paylater ? 'Utang awal (kalau ada)' : 'Saldo awal',
          hint: '0',
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(kMaxAmountDigits),
          ],
          prefix: const Text('Rp', style: AppText.body),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          _paylater
              ? 'Jadi utang ${rupiah(_typed)}'
              : (existing == null
                  ? 'Jadi ${rupiah(_initialBalance)}'
                  : 'Jadi ${rupiah(_initialBalance)} · saldo ikut menyesuaikan'),
          style: AppText.caption,
        ),
        if (_paylater) ...[
          const SizedBox(height: AppSpace.section),
          AmountField(label: 'Limit kredit (opsional)', controller: _limit),
          const SizedBox(height: AppSpace.section),
          DueDayField(day: _dueDay, onChanged: (d) => setState(() => _dueDay = d)),
        ],
        const SizedBox(height: AppSpace.section),
        const Text('Warna', style: AppText.label),
        const SizedBox(height: AppSpace.md),
        BrutalColorPicker(
          selected: colorFromHex(_color),
          onChanged: (c) => setState(() => _color = colorToHex(c)),
        ),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(label: 'Simpan', onPressed: _busy ? null : _save),
        if (existing != null) ...[
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: existing.archived ? 'Buka arsip' : 'Arsipkan dompet',
            variant: BrutalButtonVariant.white,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : () => _run(() => setWalletArchived(ref, existing, !existing.archived)),
          ),
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: 'Hapus dompet',
            variant: BrutalButtonVariant.danger,
            size: BrutalButtonSize.medium,
            onPressed: _busy ? null : () => _run(() => deleteWalletFlow(context, ref, existing)),
          ),
        ],
      ],
    );
  }
}
