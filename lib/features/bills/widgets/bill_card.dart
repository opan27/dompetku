import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../bills_controller.dart';

/// Kotak ikon 38 berwarna (gaya baris menu Akun).
class BillIconBox extends StatelessWidget {
  const BillIconBox({super.key, required this.icon, required this.color});

  final BrutalIcons icon;
  final Color color;

  @override
  Widget build(BuildContext context) => BrutalBox(
        width: AppSize.menuIcon,
        height: AppSize.menuIcon,
        color: color,
        radius: AppRadius.txIcon,
        border: AppStroke.thin,
        shadow: AppShadow.none,
        padding: EdgeInsets.zero,
        alignment: Alignment.center,
        child: BrutalIcon(icon, size: AppSize.menuGlyph),
      );
}

/// Kartu satu tagihan rutin: ikon kategori, nama, "Rp · tiap tgl N",
/// kategori · dompet, sakelar aktif. Ketuk isi kartu → ubah.
class BillCard extends ConsumerWidget {
  const BillCard({super.key, required this.bill, required this.onTap});

  final RecurringBillView bill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = bill.bill;
    final cat = bill.category;
    final sub = billSubLine(bill);
    final meta = billMetaLine(bill);
    final info = Opacity(
      opacity: b.active ? 1 : AppMotion.disabledOpacity,
      child: Row(
        children: [
          BillIconBox(
            icon: cat == null ? BrutalIcons.bill : categoryIconOf(cat.icon),
            color: cat == null ? AppColors.butter : colorFromHex(cat.color),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(b.name, style: AppText.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: AppSpace.xxs),
                Text(sub, style: AppText.labelHeavy),
                const SizedBox(height: AppSpace.xxs),
                Text(meta, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
    return BrutalBox(
      shadow: AppShadow.l,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.lg),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              label: '${b.name}, $sub, $meta${b.active ? '' : ', nonaktif'}',
              hint: 'Ketuk buat ubah',
              excludeSemantics: true,
              onTap: onTap,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppSize.menuRow),
                  child: Align(alignment: Alignment.centerLeft, child: info),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          BrutalToggle(
            value: b.active,
            semanticLabel: 'Tagihan ${b.name} aktif',
            onChanged: (v) => ref.read(billsControllerProvider).setActive(b.id, v),
          ),
        ],
      ),
    );
  }
}
