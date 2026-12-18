import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../utils/format.dart';
import 'brutal_box.dart';
import 'brutal_icon.dart';
import 'count_up_rupiah.dart' show hiddenRupiah;
import 'dashed_divider.dart';

/// Jenis transaksi untuk tampilan [TxRow] (sengaja terpisah dari lib/data).
enum TxRowKind {
  expense('keluar'),
  income('masuk'),
  transfer('transfer'),

  /// Mutasi saldo netral (utang/piutang): bukan pemasukan/pengeluaran.
  /// Nominal bertanda `+`/`−` tapi warna netral (hitam).
  neutralIn('saldo masuk'),
  neutralOut('saldo keluar');

  const TxRowKind(this.spoken);

  /// Kata yang dibacakan pembaca layar.
  final String spoken;
}

/// Satu baris transaksi (Beranda, Riwayat): ikon inisial 40×40 warna kategori,
/// nama 15/800, meta 12/600 + badge AUTO, nominal 15/900 (masuk hijau `+`,
/// keluar hitam `−`). Tinggi ±60. Opsi garis putus-putus di bawah.
class TxRow extends StatelessWidget {
  const TxRow({
    super.key,
    required this.title,
    required this.amount,
    required this.kind,
    required this.color,
    this.meta,
    this.initials,
    this.auto = false,
    this.badge,
    this.divider = false,
    this.onTap,
    this.semanticLabel,
    this.amountHidden = false,
    this.receipt = false,
  });

  /// Nama transaksi / kategori, mis. "Makan siang".
  final String title;

  /// Nominal rupiah (positif; tanda diambil dari [kind]).
  final int amount;
  final TxRowKind kind;

  /// Warna kotak ikon (warna kategori).
  final Color color;

  /// Info kecil di bawah nama, mis. "GoPay · 12.10".
  final String? meta;

  /// Isi kotak ikon (maks 2 huruf). Default: inisial dari [title].
  final String? initials;

  /// Tampilkan badge AUTO (dicatat otomatis).
  final bool auto;

  /// Teks badge kuning kecil, mis. "OCR" (scan struk). Default: "AUTO" kalau [auto].
  final String? badge;

  String? get _badge => badge ?? (auto ? 'AUTO' : null);

  /// Garis putus-putus di bawah baris (pakai untuk semua kecuali baris terakhir).
  final bool divider;

  /// `null` = baris tidak bisa ditekan.
  final VoidCallback? onTap;

  /// Default: "Makan siang, keluar Rp 25.000, GoPay, 12.10".
  final String? semanticLabel;

  /// `true` = nominal diganti [hiddenRupiah] (saldo disembunyikan), juga bagi pembaca layar.
  final bool amountHidden;

  /// `true` = ada struk tersimpan (ikon struk kecil di baris meta).
  final bool receipt;

  /// Inisial 2 huruf: "Makan siang" → "MS", "Makan" → "MA".
  static String initialsOf(String text) {
    final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '';
    if (words.length == 1) {
      final w = words.first;
      return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
    }
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  String get _amountText => amountHidden ? hiddenRupiah : switch (kind) {
        TxRowKind.income => rupiah(amount.abs(), sign: true),
        TxRowKind.expense => rupiah(-amount.abs(), sign: true),
        TxRowKind.transfer => rupiah(amount.abs()),
        TxRowKind.neutralIn => rupiah(amount.abs(), sign: true),
        TxRowKind.neutralOut => rupiah(-amount.abs(), sign: true),
      };

  String get _spoken {
    final parts = [
      title,
      '${kind.spoken} ${amountHidden ? 'nominal disembunyikan' : rupiah(amount.abs())}',
      if (meta != null && meta!.isNotEmpty) meta!.replaceAll(' · ', ', '),
      if (_badge == 'AUTO') 'dicatat otomatis' else if (_badge == 'OCR') 'dari scan struk' else if (_badge != null) _badge!,
      if (receipt) 'ada struk, ketuk buat lihat detail struk',
    ];
    return parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
      child: LayoutBuilder(builder: (context, c) => Row(
        children: [
          BrutalBox(
            width: AppSize.txIcon,
            height: AppSize.txIcon,
            color: color,
            radius: AppRadius.txIcon,
            border: AppStroke.thin,
            shadow: AppShadow.none,
            padding: EdgeInsets.zero,
            alignment: Alignment.center,
            child: Text(initials ?? initialsOf(title), style: AppText.chip, maxLines: 1),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(child: _texts()),
          const SizedBox(width: AppSpace.xl),
          // Nominal sangat besar dikecilkan agar tidak overflow di layar sempit.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: c.maxWidth * AppSize.txAmountMaxFraction),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _amountText,
                style: kind == TxRowKind.income ? AppText.amountRowIn : AppText.amountRow,
                maxLines: 1,
              ),
            ),
          ),
        ],
      )),
    );

    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel ?? _spoken,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.minTouch),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [row, if (divider) const DashedDivider()],
          ),
        ),
      ),
    );
  }

  Widget _texts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (meta != null || _badge != null || receipt) ...[
          const SizedBox(height: AppSpace.line),
          Row(
            children: [
              if (meta != null)
                Flexible(child: Text(meta!, style: AppText.meta, maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (meta != null && _badge != null) const SizedBox(width: AppSpace.sm),
              if (_badge != null)
                BrutalBox(
                  color: AppColors.yellow,
                  radius: AppRadius.badgeMini,
                  border: AppStroke.hairline,
                  shadow: AppShadow.none,
                  padding: AppSpace.badgeMini,
                  child: Text(_badge!, style: AppText.badgeMini),
                ),
              if (receipt) ...[
                const SizedBox(width: AppSpace.sm),
                Semantics(
                  label: 'Ada struk',
                  child: const BrutalIcon(BrutalIcons.receipt, size: AppSize.iconChip, key: Key('tx-receipt-icon')),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
