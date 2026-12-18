import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../receipt_detail_controller.dart';

/// Kartu "Dicatat sebagai": transaksi per kategori (−) dan piutang (+).
class RecordedAsCard extends StatelessWidget {
  const RecordedAsCard({super.key, required this.lines});

  final List<RecordedLine> lines;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      radius: AppRadius.card,
      border: AppStroke.thick,
      shadow: AppShadow.l,
      padding: AppSpace.receiptRecorded,
      clip: true,
      child: Column(children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) const DashedDivider(),
          _Row(line: lines[i]),
        ],
        if (lines.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.xl),
            child: Text('Belum ada yang dicatat dari struk ini.', style: AppText.meta),
          ),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.line});

  final RecordedLine line;

  @override
  Widget build(BuildContext context) {
    final l = line;
    final amount = l.isDebt ? ribuan(l.amount, sign: true) : ribuan(-l.amount);
    final spoken = '${l.title}, ${l.isDebt ? 'piutang' : 'keluar'} ${rupiah(l.amount)}'
        '${l.sub.isEmpty ? '' : ', ${l.sub}'}';
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
        child: Row(children: [
          BrutalBox(
            width: AppSize.txIcon,
            height: AppSize.txIcon,
            color: l.color,
            radius: l.isDebt ? AppSize.txIcon / 2 : AppRadius.txIcon,
            border: AppStroke.thin,
            shadow: AppShadow.none,
            padding: EdgeInsets.zero,
            alignment: Alignment.center,
            child: Text(l.initials, style: AppText.chip, maxLines: 1),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.title, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (l.sub.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(l.sub, style: AppText.meta, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ]),
          ),
          const SizedBox(width: AppSpace.md),
          Text(amount, style: l.isDebt ? AppText.amountRowIn : AppText.amountRow),
        ]),
      ),
    );
  }
}
