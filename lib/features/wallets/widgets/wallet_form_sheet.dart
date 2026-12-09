import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../wallets_controller.dart';
import 'wallet_flows.dart';

/// Form tambah / ubah dompet di bottom sheet: nama, jenis, saldo awal, warna.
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
  late final _amount = TextEditingController(
      text: (widget.wallet?.wallet.initialBalance ?? 0) == 0 ? '' : '${widget.wallet!.wallet.initialBalance}');
  late WalletKind _kind = widget.wallet?.wallet.kind ?? WalletKind.cash;
  late String _color = widget.wallet?.wallet.color ?? colorToHex(AppPalette.pastel.first);
  String? _error;
  bool _busy = false;

  Wallet? get _existing => widget.wallet?.wallet;
  int get _initialBalance => int.tryParse(_amount.text) ?? 0;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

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
        BrutalTextField(
          label: 'Nama dompet',
          hint: 'Misal: BCA, GoPay, Celengan',
          controller: _name,
          maxLength: walletNameMaxLength,
          textInputAction: TextInputAction.next,
          onChanged: (_) => _error == null ? null : setState(() => _error = null),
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
          label: 'Saldo awal',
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
          existing == null ? 'Jadi ${rupiah(_initialBalance)}' : 'Jadi ${rupiah(_initialBalance)} · saldo ikut menyesuaikan',
          style: AppText.caption,
        ),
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
