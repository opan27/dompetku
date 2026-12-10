import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../utils/format.dart';
import 'brutal_chip.dart';
import 'count_up_rupiah.dart' show hiddenRupiah;
import 'brutal_pressable.dart';

/// Satu tombol aksi di [WalletCard] yang terpilih.
class WalletCardAction {
  const WalletCardAction(this.label, this.onPressed, {this.dark = false});
  final String label;
  final VoidCallback? onPressed;

  /// Tombol hitam teks kuning (mis. Riwayat).
  final bool dark;
}

/// Kartu dompet (layar Dompet): radius 22, garis 3, padding 16, lingkaran dekor
/// 90 px di pojok kanan atas; nama 16/900 + badge jenis; saldo 28/900.
///
/// Terpilih: bayangan XL + naik (−2,−2), lalu muncul 3 tombol 40 px
/// (Top up, Transfer, Riwayat) atau [actions] khusus (mis. paylater "Bayar
/// tagihan"). Presentasional — data dompet dipetakan di layar.
///
/// Paylater: [balanceCaption] "Utang" di atas nominal, [details] (sisa limit,
/// jatuh tempo) di bawahnya.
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
    this.balanceCaption,
    this.details = const [],
    this.actions,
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

  /// Label kecil di atas nominal, mis. "Utang". null = tanpa label.
  final String? balanceCaption;

  /// Baris keterangan di bawah nominal (sudah disamarkan oleh pemanggil
  /// kalau saldo disembunyikan), mis. "Sisa limit Rp 1.500.000".
  final List<String> details;

  /// Menimpa tiga aksi bawaan (Top up / Transfer / Riwayat).
  final List<WalletCardAction>? actions;

  String get _balanceText => balanceHidden ? hiddenRupiah : rupiah(balance);

  List<WalletCardAction> get _actionList =>
      actions ??
      [
        if (onTopUp != null || onTransfer != null || onHistory != null) ...[
          WalletCardAction('Top up', onTopUp),
          WalletCardAction('Transfer', onTransfer),
          WalletCardAction('Riwayat', onHistory, dark: true),
        ],
      ];

  bool get _showActions => selected && _actionList.isNotEmpty;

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
        if (balanceCaption != null) Text(balanceCaption!, style: AppText.label),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(_balanceText, style: AppText.amountM),
        ),
        for (final d in details) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(d, style: AppText.meta),
        ],
      ],
    );
  }

  Widget _actions() {
    final list = _actionList;
    return Row(
      children: [
        for (final (i, a) in list.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpace.md),
          // Aksi utama (mis. "Bayar tagihan") boleh lebih lebar.
          Expanded(flex: list.length < 3 && i == 0 ? 2 : 1, child: _action(a.label, a.onPressed, dark: a.dark)),
        ],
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
