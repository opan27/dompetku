import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../utils/format.dart';
import 'brutal_chip.dart';
import 'count_up_rupiah.dart' show hiddenRupiah;
import 'brutal_pressable.dart';

/// Kartu dompet (layar Dompet): radius 22, garis 3, padding 16, lingkaran dekor
/// 90 px di pojok kanan atas; nama 16/900 + badge jenis; saldo 28/900.
///
/// Terpilih: bayangan XL + naik (−2,−2), lalu muncul 3 tombol 40 px
/// (Top up, Transfer, Riwayat). Presentasional — data dompet dipetakan di layar.
class WalletCard extends StatelessWidget {
  const WalletCard({
    super.key,
    required this.name,
    required this.kindLabel,
    required this.balance,
    required this.color,
    required this.onTap,
    this.selected = false,
    this.onTopUp,
    this.onTransfer,
    this.onHistory,
    this.semanticLabel,
    this.balanceHidden = false,
  });

  /// Nama dompet, mis. "BCA".
  final String name;

  /// Jenis dompet untuk badge, mis. "Bank", "E-wallet", "Tunai".
  final String kindLabel;

  /// Saldo rupiah (boleh minus).
  final int balance;

  /// Warna dompet.
  final Color color;

  /// Pilih kartu. `null` = nonaktif.
  final VoidCallback? onTap;
  final bool selected;

  /// Aksi yang tampil saat [selected]. Baris aksi disembunyikan kalau ketiganya `null`.
  final VoidCallback? onTopUp;
  final VoidCallback? onTransfer;
  final VoidCallback? onHistory;

  /// Default: "Dompet BCA, Bank, saldo Rp 2.800.000".
  final String? semanticLabel;

  /// `true` = saldo diganti [hiddenRupiah] (setelan sembunyikan saldo), juga bagi pembaca layar.
  final bool balanceHidden;

  String get _balanceText => balanceHidden ? hiddenRupiah : rupiah(balance);

  bool get _showActions => selected && (onTopUp != null || onTransfer != null || onHistory != null);

  @override
  Widget build(BuildContext context) {
    final card = AnimatedContainer(
      duration: AppDuration.select,
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(
        selected ? AppShadow.liftOffset.dx : 0,
        selected ? AppShadow.liftOffset.dy : 0,
        0,
      ),
      // Padding = tebal garis: isi & lingkaran dekor terpotong di dalam garis.
      padding: const EdgeInsets.all(AppStroke.thick),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.cardLarge),
        boxShadow: AppShadow.hard(selected ? AppShadow.xl : AppShadow.m),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.cardLarge),
        border: Border.all(color: AppColors.ink, width: AppStroke.thick),
      ),
      child: Stack(
        children: [
          Positioned(
            right: AppSize.walletDecoOffset,
            top: AppSize.walletDecoOffset,
            child: Container(
              width: AppSize.walletDeco,
              height: AppSize.walletDeco,
              decoration: BoxDecoration(
                color: AppColors.decoWhite,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ink, width: AppStroke.thick),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _infoButton(),
              if (_showActions)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.card, 0, AppSpace.card, AppSpace.card),
                  child: _actions(),
                ),
            ],
          ),
        ],
      ),
    );

    // Kontainer tanpa aksi: area info & tiap tombol aksi jadi node saudara,
    // jadi tidak ada tombol di dalam tombol (TalkBack/VoiceOver).
    return Semantics(container: true, explicitChildNodes: true, child: card);
  }

  /// Area info (nama, jenis, saldo) = satu tombol "pilih dompet". Tap di sini
  /// tidak menangkap tap baris aksi karena baris aksi ada di luar area ini.
  Widget _infoButton() {
    final enabled = onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: selected,
      label: semanticLabel ??
          'Dompet $name, $kindLabel, saldo ${balanceHidden ? 'disembunyikan' : rupiah(balance)}',
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Padding(
          // Jarak ke baris aksi (lg) ikut masuk area tap info.
          padding: EdgeInsets.fromLTRB(
            AppSpace.card,
            AppSpace.card,
            AppSpace.card,
            _showActions ? AppSpace.lg : AppSpace.card,
          ),
          child: ExcludeSemantics(child: _info()),
        ),
      ),
    );
  }

  Widget _info() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: AppSpace.md),
            BrutalChip(label: kindLabel, size: BrutalChipSize.tiny),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(_balanceText, style: AppText.amountM),
        ),
      ],
    );
  }

  Widget _actions() {
    return Row(
      children: [
        Expanded(child: _action('Top up', onTopUp)),
        const SizedBox(width: AppSpace.md),
        Expanded(child: _action('Transfer', onTransfer)),
        const SizedBox(width: AppSpace.md),
        Expanded(child: _action('Riwayat', onHistory, dark: true)),
      ],
    );
  }

  Widget _action(String label, VoidCallback? onPressed, {bool dark = false}) {
    return BrutalPressable(
      onPressed: onPressed,
      color: dark ? AppColors.ink : AppColors.surface,
      height: AppSize.walletAction,
      width: double.infinity,
      radius: AppRadius.walletAction,
      border: AppStroke.medium,
      shadow: AppShadow.none,
      semanticLabel: '$label $name',
      child: Text(
        label,
        style: AppText.labelHeavy.copyWith(color: dark ? AppColors.yellow : AppColors.ink),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
